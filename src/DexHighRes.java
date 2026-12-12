// Turns Samsung's "high resolutions for external desktop" switch on (default) or off.
// With it on, DexController writes 0 to /sys/class/dp_sec/dex and the DisplayPort driver stops
// limiting DeX to 50-60 Hz modes. Run as the shell user:
//   CLASSPATH=highres.dex app_process / DexHighRes on|off
public class DexHighRes {
    public static void main(String[] args) throws Exception {
        boolean on = args.length == 0 || !"off".equals(args[0]);
        Object tasks = Class.forName("android.app.ActivityTaskManager").getMethod("getService").invoke(null);
        Object dexBinder = tasks.getClass().getMethod("getMultiTaskingBinder").invoke(tasks);
        dexBinder.getClass().getMethod("enableHighResolutionsForExternalDesktop", boolean.class).invoke(dexBinder, on);
        System.out.println(on ? "on" : "off");
    }
}
