# SynthArch Theme Colors (Fedora/RHEL)
if status is-interactive
    # Core colors
    set -g fish_color_normal f8f8f2
    set -g fish_color_command fe7f2d
    set -g fish_color_param fe7f2d
    set -g fish_color_keyword EAF06A
    set -g fish_color_operator EAF06A
    set -g fish_color_quote EAF06A
    set -g fish_color_end fe7f2d

    # Errors and warnings
    set -g fish_color_error dc143c
    set -g fish_color_cancel dc143c --reverse
    set -g fish_color_status dc143c

    # Comments and autosuggestions
    set -g fish_color_comment fe7f2d
    set -g fish_color_autosuggestion 7a3e12

    # Paths
    set -g fish_color_cwd EAF06A
    set -g fish_color_cwd_root dc143c
    set -g fish_color_valid_path --underline

    # Selection and search
    set -g fish_color_selection --background=3a1f0b
    set -g fish_color_search_match --background=3a1f0b

    # Pager colors
    set -g fish_pager_color_completion f8f8f2
    set -g fish_pager_color_description fe7f2d
    set -g fish_pager_color_prefix EAF06A
    set -g fish_pager_color_selected_background --background=3a1f0b
    set -g fish_pager_color_selected_completion f8f8f2
    set -g fish_pager_color_selected_description fe7f2d
    set -g fish_pager_color_selected_prefix EAF06A
end
