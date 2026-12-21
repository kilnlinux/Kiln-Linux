// Kiln's default Plasma layout (first login of a new user): a thin floating
// bar along the top and a centred dock that steps aside for windows. Both are
// translucent, so KWin's blur shows the wallpaper through them.
// Plasma scripting API: https://develop.kde.org/docs/plasma/scripting/

var bar = new Panel;
bar.location = "top";
bar.height = 30;
bar.floating = true;
bar.opacity = "translucent";

var menu = bar.addWidget("org.kde.plasma.kickoff");
menu.currentConfigGroup = ["General"];
menu.writeConfig("icon", "@DISTRO_ID@");
bar.addWidget("org.kde.plasma.pager");
bar.addWidget("org.kde.plasma.panelspacer");
var clock = bar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateDisplayFormat", "BesideTime");
bar.addWidget("org.kde.plasma.panelspacer");
bar.addWidget("org.kde.plasma.systemtray");

var dock = new Panel;
dock.location = "bottom";
dock.height = 52;
dock.floating = true;
dock.opacity = "translucent";
dock.lengthMode = "fit";
dock.alignment = "center";
dock.hiding = "dodgewindows";

var tasks = dock.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:firefox.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:kiln-hub.desktop",
    "applications:systemsettings.desktop"
].join(","));

var desktops = desktopsForActivity(currentActivity());
for (var i = 0; i < desktops.length; i++) {
    desktops[i].wallpaperPlugin = "org.kde.image";
}
