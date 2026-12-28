# How the window of GlassEdge.dmg looks. Used by scripts/release.sh, which passes the app.
app = defines['app']  # noqa: F821, comes from dmgbuild
files = [app]
symlinks = {'Applications': '/Applications'}
icon = app + '/Contents/Resources/AppIcon.icns'
background = 'scripts/dmg/background.tiff'  # drawn by background.html
format = 'ULFO'
filesystem = 'HFS+'
window_rect = ((240, 200), (640, 460))
default_view = 'icon-view'
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
icon_size = 112
text_size = 13
icon_locations = {'GlassEdge.app': (170, 220), 'Applications': (470, 220)}
