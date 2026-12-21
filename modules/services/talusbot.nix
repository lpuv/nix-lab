{ config, pkgs, ... }:

# watches talusbot's github notifications for "@talusbot ..." comments from
# lpuv, and hands them to the workflow in lpuv/talusbot that does the work
let
  listen = pkgs.writeShellApplication {
    name = "talusbot-listen";
    runtimeInputs = [
      pkgs.gh
      pkgs.jq
      pkgs.coreutils
    ];
    text = ''
      GH_TOKEN=$(cat "$CREDENTIALS_DIRECTORY/token")
      export GH_TOKEN
      state="$STATE_DIRECTORY/since"

      # overlap the last check by 5 minutes, since notifications can lag
      next=$(date -u -d '5 minutes ago' +%FT%TZ)
      since=$(cat "$state" 2>/dev/null || echo "$next")

      threads=$(gh api --paginate "notifications?all=true&since=$since" --jq '
        .[] | select(.subject.type == "Issue" or .subject.type == "PullRequest")
        | "\(.repository.full_name) \(.subject.url | split("/") | last) \(.subject.type)"')

      failed=0

      handle() { # repo number kind
        local ids id status
        # only a first filter: maintainers can edit other people's comments, so
        # do.yml checks who last edited it before doing anything
        ids=$(gh api --paginate "repos/$1/$3/$2/comments?since=$since" --jq '
          .[] | select(.user.login == "lpuv" and (.body | startswith("@talusbot "))) | .id') || { failed=1; return 0; }
        for id in $ids; do
          # github answers 201 only the first time, so the reaction doubles as
          # the "already handled" marker
          status=$(gh api -i "repos/$1/$3/comments/$id/reactions" -f content=eyes) || { failed=1; continue; }
          [[ "''${status%%$'\n'*}" == *" 201"* ]] || continue
          echo "$1#$2: comment $id"
          if ! gh api --silent repos/lpuv/talusbot/actions/workflows/do.yml/dispatches -f ref=main \
            -f "inputs[repo]=$1" -f "inputs[number]=$2" -f "inputs[comment]=$id" -f "inputs[kind]=$3"; then
            # undo the marker so the next check tries again
            failed=1
            gh api -X DELETE "repos/$1/$3/comments/$id/reactions/$(tail -n 1 <<<"$status" | jq .id)" || true
          fi
        done
      }

      while read -r repo number type; do
        [ -n "$repo" ] || continue
        handle "$repo" "$number" issues
        if [ "$type" = PullRequest ]; then handle "$repo" "$number" pulls; fi
      done <<<"$threads"

      # after a failure, keep looking back to the same point, for up to a day
      if [ "$failed" = 1 ] && [[ "$since" > "$(date -u -d '1 day ago' +%FT%TZ)" ]]; then
        next=$since
      fi
      echo "$next" > "$state"
    '';
  };
in
{
  age.secrets."talusbot-token".file = ../../secrets/talusbot-token.age;

  systemd.services.talusbot-listen = {
    description = "Check for @talusbot mentions";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${listen}/bin/talusbot-listen";
      LoadCredential = "token:${config.age.secrets."talusbot-token".path}";
      DynamicUser = true;
      StateDirectory = "talusbot";
      Environment = "HOME=%S/talusbot";
      TimeoutStartSec = "2min";
      # log our own output, but not systemd's start/stop lines every minute
      SyslogLevel = "notice";
      LogLevelMax = "notice";
    };
  };

  systemd.timers.talusbot-listen = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      # github asks for at least 60s between checks
      OnUnitInactiveSec = "60s";
      AccuracySec = "1s";
    };
  };
}
