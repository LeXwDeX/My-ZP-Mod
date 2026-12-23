package com.pzoptimizer;

import java.util.concurrent.Callable;

/** Stub: like the real one on a dedicated server, the task ends up on the calling thread. */
public final class GameThreadQueue {
    public static <T> T runOnGameThread(Callable<T> task) throws Throwable {
        return task.call();
    }
}
