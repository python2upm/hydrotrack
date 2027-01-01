package com.python2.hydrotrack;

import android.app.Activity;
import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.util.Log;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

import io.flutter.FlutterInjector;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.embedding.engine.dart.DartExecutor;
import io.flutter.plugin.common.MethodChannel;

/** One wakeup for the next local time. Flutter owns the reminder rules and data. */
public final class ReminderReceiver extends BroadcastReceiver {
    private static final String CHANNEL = "hydrotrack/reminders";
    private static final String FIRE = "com.python2.hydrotrack.REMINDER";
    private static final String TAG = "HydroTrackReminders";

    public static void register(Activity activity, FlutterEngine engine) {
        new MethodChannel(engine.getDartExecutor(), CHANNEL).setMethodCallHandler((call, result) -> {
            try {
                switch (call.method) {
                    case "settings":
                        Intent settings = Build.VERSION.SDK_INT >= 26
                                ? new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, activity.getPackageName())
                                : new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:" + activity.getPackageName()));
                        activity.startActivity(settings);
                        break;
                    case "schedule":
                        Number owner = call.argument("userId");
                        List<Integer> minutes = call.argument("minutes");
                        Set<String> slots = new HashSet<>();
                        for (int minute : minutes) slots.add(String.valueOf(minute));
                        preferences(activity).edit().putLong("owner", owner.longValue())
                                .putStringSet("slots", slots).apply();
                        arm(activity);
                        break;
                    case "cancel":
                        preferences(activity).edit().clear().apply();
                        arm(activity);
                        break;
                    default:
                        result.notImplemented();
                        return;
                }
                result.success(null);
            } catch (RuntimeException e) {
                result.error("reminders", e.getMessage(), null);
            }
        });
    }

    private static SharedPreferences preferences(Context context) {
        return context.getSharedPreferences(CHANNEL.replace('/', '_'), Context.MODE_PRIVATE);
    }

    private static void arm(Context context) {
        AlarmManager alarms = context.getSystemService(AlarmManager.class);
        SharedPreferences prefs = preferences(context);
        Set<String> slots = prefs.getStringSet("slots", java.util.Collections.emptySet());
        Intent alarm = new Intent(context, ReminderReceiver.class).setAction(FIRE);
        long due = nextTime(slots, System.currentTimeMillis(), ZoneId.systemDefault());
        alarm.putExtra("due", due).putExtra("owner", prefs.getLong("owner", -1));
        PendingIntent operation = PendingIntent.getBroadcast(context, 38, alarm,
                PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        if (due == Long.MAX_VALUE) {
            alarms.cancel(operation);
            return;
        }
        // Don't require the special exact-alarm permission for a hydration app.
        if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
            try {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, operation);
                return;
            } catch (SecurityException ignored) {
                // Access may be revoked between the permission check and scheduling.
            }
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, operation);
    }

    static long nextTime(Set<String> slots, long now, ZoneId zone) {
        LocalDate today = Instant.ofEpochMilli(now).atZone(zone).toLocalDate();
        long earliest = Long.MAX_VALUE;
        for (String slot : slots) {
            int minute = Integer.parseInt(slot);
            LocalTime time = LocalTime.of(minute / 60, minute % 60);
            // Skip a missing wall-clock minute on a daylight-saving transition.
            for (int day = 0; day <= 2; day++) {
                ZonedDateTime candidate = today.plusDays(day).atTime(time).atZone(zone);
                long millis = candidate.toInstant().toEpochMilli();
                if (millis > now && candidate.toLocalTime().equals(time)) {
                    earliest = Math.min(earliest, millis);
                    break;
                }
            }
        }
        return earliest;
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        try {
            // Re-arm before dispatch so a slow or failed delivery cannot end the series.
            arm(context);
            if (!FIRE.equals(intent.getAction())) return;
            long owner = intent.getLongExtra("owner", -1);
            long due = intent.getLongExtra("due", -1);
            if (owner < 1 || due < 0 || owner != preferences(context).getLong("owner", -1)) return;
            dispatch(context.getApplicationContext(), owner, due);
        } catch (RuntimeException e) {
            Log.e(TAG, "Could not process reminder", e);
        }
    }

    private void dispatch(Context context, long owner, long due) {
        PendingResult pending = goAsync();
        Handler main = new Handler(Looper.getMainLooper());
        FlutterEngine engine;
        try {
            engine = new FlutterEngine(context);
        } catch (RuntimeException e) {
            pending.finish();
            throw e;
        }
        Runnable finish = () -> {
            try {
                engine.destroy();
            } finally {
                pending.finish();
            }
        };
        main.postDelayed(finish, 8000);
        MethodChannel channel = new MethodChannel(engine.getDartExecutor(), CHANNEL);
        channel.setMethodCallHandler((call, result) -> {
            if (!"finished".equals(call.method)) {
                result.notImplemented();
                return;
            }
            result.success(null);
            main.removeCallbacks(finish);
            main.post(finish);
        });
        String bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath();
        engine.getDartExecutor().executeDartEntrypoint(
                new DartExecutor.DartEntrypoint(bundle, "deliverHydrationReminder"),
                Arrays.asList(String.valueOf(owner), String.valueOf(due)));
    }
}
