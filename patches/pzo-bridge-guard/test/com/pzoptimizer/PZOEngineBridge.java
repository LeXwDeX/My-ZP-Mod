package com.pzoptimizer;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/** Stub in the shape of PZO 4.7.3: a hook thread and a main-thread binding, both through attemptAttach. */
public class PZOEngineBridge {
    public static final List<String> attached = Collections.synchronizedList(new ArrayList<>());
    public static Thread hook;

    public static synchronized void initialize() {
        hook = new Thread(() -> {
            try {
                GameThreadQueue.runOnGameThread(PZOEngineBridge::attemptAttach);
            } catch (Throwable ignored) {
            }
        });
        hook.setName("PZO-Kahlua-Bridge-Hook");
        hook.start();
    }

    public static void onLuaEnvCreated() {
        attemptAttach(false);
    }

    private static boolean attemptAttach() {
        return attemptAttach(true);
    }

    private static boolean attemptAttach(boolean ui) {
        attached.add(Thread.currentThread().getName() + ":" + ui);
        return true;
    }
}
