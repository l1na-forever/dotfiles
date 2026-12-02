# Welcome banner: hostname-themed colors, recent repos, and GitHub PRs.
#
#   - The theme hue is derived from a CRC of $hostname (mod 360), so each
#     machine gets a stable, distinct color. Override per machine with
#     `set -U fish_greeting_hue <0-359>` if the hash lands somewhere ugly.
#   - GitHub PRs needing attention are read from $XDG_STATE_HOME/github-prs.json
#     (default ~/.local/state/), written hourly by ~/.local/bin/github-prs.sh.
#     The section is omitted when that file doesn't exist.

function fish_greeting --description 'Hostname-themed welcome banner'
    # --- theme ---------------------------------------------------------------
    set -l hue (math (string split ' ' -- (printf %s $hostname | cksum))[1] % 360)
    set -q fish_greeting_hue; and set hue (math "$fish_greeting_hue % 360")

    set -l accent (__fish_greeting_hsl $hue 0.70 0.68) # bright: banner, ages
    set -l muted (__fish_greeting_hsl $hue 0.30 0.50) # chrome: rules, headers
    set -l ink (__fish_greeting_hsl $hue 0.60 0.12) # dark text on the accent

    # First-column width shared by both tables and the banner rule (rows are
    # $w + 29 wide): 56, shrinking to fit narrow terminals, never below 28.
    set -l w (math "max(28, min(56, $COLUMNS - 31))")

    # --- banner --------------------------------------------------------------
    echo
    printf '  %s %s %s' (set_color -o -b $accent $ink) $hostname (set_color normal)
    printf ' %s%s%s\n' (set_color $muted) (string repeat -n (math "max(0, $w + 24 - $(string length -- $hostname))") ─) (set_color normal)

    # --- 5 most recently modified repos in ~/code ----------------------------
    # Repos are ~/code/* dirs containing .git; plain grouping dirs (e.g.
    # ~/code/aur/) are searched one level deeper. temp-clones is skipped.
    if test -d ~/code
        set -l repos
        for dir in ~/code/*/
            if test -e $dir.git
                set -a repos $dir
            else if test (path basename -- $dir) != temp-clones
                set -l nested $dir*/.git # `set` tolerates an empty glob
                set -a repos (path dirname -- $nested)
            end
        end
        set repos (path normalize -- $repos)

        set -l recent
        if set -q repos[1]
            set -l mtimes (path mtime -- $repos)
            set recent (for i in (seq (count $repos))
                    echo $mtimes[$i] $repos[$i]
                end | sort -rn)[1..5]
        end

        if set -q recent[1]
            set -l stamps (string split -f1 ' ' -- $recent)
            set -l dates (printf '@%s\n' $stamps | date -f - '+%a %d %b %H:%M' 2>/dev/null)
            set -l now (date +%s)

            echo
            printf "  %s%-"$w"s %8s%s\n" (set_color $muted) REPO MODIFIED (set_color normal)
            for i in (seq (count $recent))
                set -l name (string replace -- ~/code/ '' (string replace -r '^\d+ ' '' -- $recent[$i]))
                printf "  %-"$w"s " (string shorten -m $w -- $name)
                printf '%s%8s%s  ' (set_color -o $accent) (__fish_greeting_age (math $now - $stamps[$i])) (set_color normal)
                printf '%s%s%s\n' (set_color $muted) "$dates[$i]" (set_color normal)
            end
        end
    end

    # --- GitHub PRs needing attention ----------------------------------------
    # Written hourly by ~/.local/bin/github-prs.sh (its header documents the
    # format). The file is only replaced on a successful sync, so its mtime is
    # the last-sync time; older than 3h gets a "stale" marker.
    set -l state ~/.local/state
    set -q XDG_STATE_HOME[1]; and set state $XDG_STATE_HOME
    set -l prs_file $state/github-prs.json

    if test -r $prs_file
        set -l max 6
        # Line 1: "user<TAB>total"; then one TSV row per shown PR.
        set -l rows (jq -r --argjson max $max '
            (.prs // []) as $prs
            | "\(.user // "")\t\($prs | length)",
              ($prs[:$max][] | [
                  .reason, .repo, (.number | tostring), .url, (.draft | tostring),
                  (try (now - (.updated | fromdateiso8601) | floor | tostring) catch ""),
                  (.title | gsub("[\t\r\n]"; " "))
              ] | join("\t"))' $prs_file 2>/dev/null)

        if set -q rows[1]
            set -l meta (string split \t -- $rows[1])
            set -e rows[1]
            set -l synced (path mtime -R -- $prs_file)
            set -l stale
            if test $synced -gt 10800
                set stale '  '(set_color -o $accent)stale(set_color normal)(set_color $muted)' · synced '(__fish_greeting_age $synced)(set_color normal)
            end

            echo
            if test "$meta[2]" = 0
                printf '  %sPULL REQUESTS  nothing waiting%s%s\n' (set_color $muted) (set_color normal) "$stale"
            else
                printf "  %s%-"$w"s %8s%s%s\n" (set_color $muted) 'PULL REQUESTS' UPDATED (set_color normal) "$stale"
                # Mirrors the repo table: title | age | "reason repo#N" (muted,
                # in the 16 columns the dates use).
                for row in $rows
                    set -l f (string split \t -- $row)
                    set -l age ''
                    test -n "$f[6]"; and set age (__fish_greeting_age $f[6])

                    set -l title $f[7]
                    set -l title_color normal
                    if test "$f[5]" = true
                        set title "[draft] $title"
                        set title_color $muted
                    end
                    set title (string shorten -m $w -- $title)

                    # Drop "owner/" on my own repos; shorten the repo, never the #N.
                    set -l repo $f[2]
                    test -n "$meta[1]"; and set repo (string replace -- "$meta[1]/" '' $repo)
                    set -l room (math "max(2, 16 - $(string length -- "$f[1] #$f[3]"))")
                    set -l ref (string shorten -m $room -- $repo)#$f[3]

                    printf '  %s%s%s%s ' (set_color $title_color) $title (set_color normal) \
                        (string repeat -n (math "$w - $(string length -- $title)") ' ')
                    printf '%s%8s%s  ' (set_color -o $accent) $age (set_color normal)
                    # repo#N is an OSC 8 hyperlink to the PR.
                    printf '%s%s \e]8;;%s\a%s\e]8;;\a%s\n' (set_color $muted) $f[1] $f[4] $ref (set_color normal)
                end
                if test $meta[2] -gt $max
                    printf '  %s+%d more%s\n' (set_color $muted) (math $meta[2] - $max) (set_color normal)
                end
            end
        end
    end

    echo
end

# Seconds -> compact relative age ("now", "12m ago", "3d ago", "2mo ago", ...).
function __fish_greeting_age -a s
    for unit in y:31557600 mo:2629800 w:604800 d:86400 h:3600 m:60
        set -l u (string split : -- $unit)
        if test $s -ge $u[2]
            echo (math "floor($s / $u[2])")$u[1] ago
            return
        end
    end
    echo now
end

# HSL (h in degrees, s/l in 0..1) -> "rrggbb" hex, as accepted by set_color.
function __fish_greeting_hsl -a h s l
    set -l c (math "(1 - abs(2 * $l - 1)) * $s")
    set -l x (math "$c * (1 - abs(($h / 60) % 2 - 1))")
    set -l m (math "$l - $c / 2")
    set -l rgb
    switch (math "floor($h / 60)")
        case 0
            set rgb $c $x 0
        case 1
            set rgb $x $c 0
        case 2
            set rgb 0 $c $x
        case 3
            set rgb 0 $x $c
        case 4
            set rgb $x 0 $c
        case '*'
            set rgb $c 0 $x
    end
    for v in $rgb
        printf %02x (math "round(($v + $m) * 255)")
    end
end
