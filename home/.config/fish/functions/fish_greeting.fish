# Welcome banner: hostname-themed colors, recent repos, and a local MOTD.
#
#   - The theme hue is derived from a CRC of $hostname (mod 360), so each
#     machine gets a stable, distinct color. Override per machine with
#     `set -U fish_greeting_hue <0-359>` if the hash lands somewhere ugly.
#   - The MOTD is read from $XDG_STATE_HOME/motd (default ~/.local/state/motd)
#     and shown only when that file exists and is non-empty.

function fish_greeting --description 'Hostname-themed welcome banner'
    # --- theme ---------------------------------------------------------------
    set -l hue (math (string split ' ' -- (printf %s $hostname | cksum))[1] % 360)
    set -q fish_greeting_hue; and set hue (math "$fish_greeting_hue % 360")

    set -l accent (__fish_greeting_hsl $hue 0.70 0.68) # bright: banner, %CPU
    set -l muted (__fish_greeting_hsl $hue 0.30 0.50) # chrome: rules, headers
    set -l ink (__fish_greeting_hsl $hue 0.60 0.12) # dark text on the accent

    # --- banner --------------------------------------------------------------
    echo
    printf '  %s %s %s' (set_color -o -b $accent $ink) $hostname (set_color normal)
    printf ' %s%s%s\n' (set_color $muted) (string repeat -n (math "max(0, 52 - $(string length -- $hostname))") ─) (set_color normal)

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
            printf '  %s%-28s %8s%s\n' (set_color $muted) REPO MODIFIED (set_color normal)
            for i in (seq (count $recent))
                set -l name (string replace -- ~/code/ '' (string replace -r '^\d+ ' '' -- $recent[$i]))
                printf '  %-28s ' (string shorten -m 28 -- $name)
                printf '%s%8s%s  ' (set_color -o $accent) (__fish_greeting_age (math $now - $stamps[$i])) (set_color normal)
                printf '%s%s%s\n' (set_color $muted) "$dates[$i]" (set_color normal)
            end
        end
    end

    # --- local MOTD ----------------------------------------------------------
    set -l state ~/.local/state
    set -q XDG_STATE_HOME[1]; and set state $XDG_STATE_HOME
    set -l motd $state/motd

    if test -s $motd -a -r $motd
        echo
        set -l bar (set_color $muted)'  │ '(set_color normal)
        printf '%s\n' (string replace -r '^' $bar < $motd)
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
