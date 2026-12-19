import java.lang.invoke.MethodHandle;
import java.lang.invoke.MethodHandles;
import java.lang.invoke.MethodType;
import java.lang.ref.WeakReference;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.List;
import java.util.concurrent.atomic.AtomicLong;

public final class MyZombieTweaksRuntime {
    private static final int CONTAINER_SETS = 512;
    private static final int CONTAINER_MASK = CONTAINER_SETS - 1;
    private static final int FAV_SETS = 512;
    private static final int FAV_MASK = FAV_SETS - 1;
    private static final int MAX_BUBBLE_DEPTH = 8;

    private static final long WEIGHT_TTL_NS = parseTtlMs("mzt.weightCacheMs", 300L) * 1_000_000L;
    private static final long FAV_TTL_NS = parseTtlMs("mzt.favCacheMs", 500L) * 1_000_000L;

    private static final ContainerEntry[] CONTAINER_WAY0 = new ContainerEntry[CONTAINER_SETS];
    private static final ContainerEntry[] CONTAINER_WAY1 = new ContainerEntry[CONTAINER_SETS];

    private static final FavEntry[] FAV_WAY0 = new FavEntry[FAV_SETS];
    private static final FavEntry[] FAV_WAY1 = new FavEntry[FAV_SETS];

    private static final AtomicLong CONTENTS_HITS = new AtomicLong();
    private static final AtomicLong CONTENTS_MISSES = new AtomicLong();
    private static final AtomicLong CAPACITY_HITS = new AtomicLong();
    private static final AtomicLong CAPACITY_MISSES = new AtomicLong();
    private static final AtomicLong INVALIDATIONS = new AtomicLong();
    private static final AtomicLong FAV_HITS = new AtomicLong();
    private static final AtomicLong FAV_MISSES = new AtomicLong();
    private static final AtomicLong CONTAINER_RECOVERED = new AtomicLong();
    private static final AtomicLong REMOTE_CONTAINER_SUPPRESSED = new AtomicLong();
    private static final AtomicLong CAN_SEE_SUPPRESSED = new AtomicLong();
    private static final AtomicLong CHARACTER_SAVE_SKIPPED = new AtomicLong();

    private static volatile boolean reflectionInit;
    private static volatile MethodHandle mhContainingItem;
    private static volatile MethodHandle mhItemContainer;

    private static volatile boolean cidReflectionInit;
    private static volatile boolean cidReflectionReady;
    private static Field fGameClientClient;
    private static Field fCidPlayer;
    private static Field fCidWorldItemId;
    private static Field fCidX;
    private static Field fCidY;
    private static Field fCidZ;
    private static Method mConnGetPlayer;
    private static Method mPlayerIsLocal;
    private static Method mPlayerGetSquare;
    private static Method mPlayerGetInventory;
    private static Field fIsoPlayerPlayers;
    private static Field fIsoWorldInstance;
    private static Field fIsoWorldCurrentCell;
    private static Method mCellGetGridSquare;
    private static Method mSquareGetX;
    private static Method mSquareGetY;
    private static Method mSquareGetZ;
    private static Method mSquareGetWorldObjects;
    private static Method mWorldObjGetItem;
    private static Method mItemGetId;
    private static Class<?> clsInventoryContainer;
    private static Method mInvContainerGetContainer;
    private static Method mContainerGetItemRec;
    private static Method mDebugTypeError;
    private static Method mDebugLogLog;

    static {
        Runtime.getRuntime().addShutdownHook(new Thread(() -> {
            long ch = CONTENTS_HITS.get(), cm = CONTENTS_MISSES.get();
            long kh = CAPACITY_HITS.get(), km = CAPACITY_MISSES.get();
            long fh = FAV_HITS.get(), fm = FAV_MISSES.get();
            long rec = CONTAINER_RECOVERED.get(), sup = REMOTE_CONTAINER_SUPPRESSED.get();
            long seen = CAN_SEE_SUPPRESSED.get();
            long skipped = CHARACTER_SAVE_SKIPPED.get();
            if (ch + cm + kh + km + fh + fm + rec + sup + seen + skipped > 0L) {
                System.out.println("[MyZombieTweaks] cache stats: contents=" + ch + "/" + (ch + cm)
                    + " capacity=" + kh + "/" + (kh + km)
                    + " favRecipe=" + fh + "/" + (fh + fm)
                    + " invalidations=" + INVALIDATIONS.get()
                    + " containerRecovered=" + rec
                    + " remoteSuppressed=" + sup
                    + " canSeeSuppressed=" + seen
                    + " characterSaveSkipped=" + skipped);
            }
        }, "MZT-CacheStats"));
    }

    private MyZombieTweaksRuntime() {
    }

    private static long parseTtlMs(String prop, long fallback) {
        String raw = System.getProperty(prop);
        if (raw == null || raw.isBlank()) {
            return fallback;
        }
        try {
            return Math.max(0L, Long.parseLong(raw.trim()));
        } catch (NumberFormatException ignored) {
            return fallback;
        }
    }

    public static long getWeightTtlMs() {
        return WEIGHT_TTL_NS / 1_000_000L;
    }

    public static long getFavTtlMs() {
        return FAV_TTL_NS / 1_000_000L;
    }

    public static long getContentsHits() { return CONTENTS_HITS.get(); }
    public static long getContentsMisses() { return CONTENTS_MISSES.get(); }
    public static long getCapacityHits() { return CAPACITY_HITS.get(); }
    public static long getCapacityMisses() { return CAPACITY_MISSES.get(); }
    public static long getInvalidations() { return INVALIDATIONS.get(); }
    public static long getFavHits() { return FAV_HITS.get(); }
    public static long getFavMisses() { return FAV_MISSES.get(); }
    public static long getContainerRecovered() { return CONTAINER_RECOVERED.get(); }
    public static long getRemoteContainerSuppressed() { return REMOTE_CONTAINER_SUPPRESSED.get(); }
    public static long getCanSeeSuppressed() { return CAN_SEE_SUPPRESSED.get(); }
    public static long getCharacterSaveSkipped() { return CHARACTER_SAVE_SKIPPED.get(); }

    public static void noteCanSeeFailure(Throwable error) {
        if (CAN_SEE_SUPPRESSED.incrementAndGet() == 1L) {
            System.out.println("[MyZombieTweaks] IsoPlayer.checkCanSeeClient hit a NullPointerException (null sprite on a square in line of sight); treating as visible: " + error);
        }
    }

    // Called from ServerPlayerDB.serverUpdateNetworkCharacterInt when the serialized character is missing (the
    // engine could not write it into its buffer); the save is skipped so the previous DB row survives. Never throws.
    public static void noteSkippedCharacterSave(String username, String playerName) {
        try {
            long total = CHARACTER_SAVE_SKIPPED.incrementAndGet();
            System.err.println("[MyZombieTweaks] character save skipped, serialized data missing (buffer == null); "
                + "previous DB row kept for username=" + username + " player=" + playerName + " (skipped so far: " + total + ")");
        } catch (Throwable ignored) {
        }
    }
    private static final class ContainerEntry {
        final WeakReference<Object> ref;
        volatile int gen;
        volatile boolean contentsValid;
        volatile float contentsWeight;
        volatile int contentsItemSize;
        volatile long contentsTimeNs;
        volatile boolean capacityValid;
        volatile float capacityWeight;
        volatile int capacityItemSize;
        volatile long capacityTimeNs;
        volatile long lastTouchNs;

        ContainerEntry(Object container, long now) {
            this.ref = new WeakReference<>(container);
            this.lastTouchNs = now;
        }
    }

    private static final class FavEntry {
        final WeakReference<Object> scriptItemRef;
        final WeakReference<Object> playerRef;
        volatile boolean value;
        volatile long timeNs;
        volatile long lastTouchNs;

        FavEntry(Object scriptItem, Object player, boolean value, long now) {
            this.scriptItemRef = new WeakReference<>(scriptItem);
            this.playerRef = new WeakReference<>(player);
            this.value = value;
            this.timeNs = now;
            this.lastTouchNs = now;
        }
    }

    private static int containerBucket(Object container) {
        int h = System.identityHashCode(container);
        return (h ^ (h >>> 16)) & CONTAINER_MASK;
    }

    private static ContainerEntry findContainer(Object container) {
        int idx = containerBucket(container);
        ContainerEntry e0 = CONTAINER_WAY0[idx];
        if (e0 != null && e0.ref.get() == container) {
            return e0;
        }
        ContainerEntry e1 = CONTAINER_WAY1[idx];
        if (e1 != null && e1.ref.get() == container) {
            return e1;
        }
        return null;
    }

    private static ContainerEntry getOrCreateContainer(Object container, long now) {
        int idx = containerBucket(container);
        ContainerEntry e0 = CONTAINER_WAY0[idx];
        if (e0 != null && e0.ref.get() == container) {
            e0.lastTouchNs = now;
            return e0;
        }
        ContainerEntry e1 = CONTAINER_WAY1[idx];
        if (e1 != null && e1.ref.get() == container) {
            e1.lastTouchNs = now;
            return e1;
        }
        ContainerEntry fresh = new ContainerEntry(container, now);
        if (e0 == null || e0.ref.get() == null) {
            CONTAINER_WAY0[idx] = fresh;
        } else if (e1 == null || e1.ref.get() == null) {
            CONTAINER_WAY1[idx] = fresh;
        } else if (e0.lastTouchNs <= e1.lastTouchNs) {
            CONTAINER_WAY0[idx] = fresh;
        } else {
            CONTAINER_WAY1[idx] = fresh;
        }
        return fresh;
    }

    public static long beginContentsWeight(Object container, int itemSize) {
        if (WEIGHT_TTL_NS <= 0L || container == null) {
            return Long.MIN_VALUE;
        }
        long now = System.nanoTime();
        ContainerEntry e = findContainer(container);
        if (e != null && e.contentsValid && e.contentsItemSize == itemSize
            && (now - e.contentsTimeNs) < WEIGHT_TTL_NS) {
            e.lastTouchNs = now;
            CONTENTS_HITS.incrementAndGet();
            return Float.floatToRawIntBits(e.contentsWeight) & 0xFFFF_FFFFL;
        }
        CONTENTS_MISSES.incrementAndGet();
        if (e == null) {
            e = getOrCreateContainer(container, now);
        }
        return -((e.gen & 0xFFFF_FFFFL) + 1L);
    }

    public static float storeContentsWeight(float weight, Object container, int itemSize, long token) {
        if (token == Long.MIN_VALUE || WEIGHT_TTL_NS <= 0L || container == null || Float.isNaN(weight)) {
            return weight;
        }
        long expectedGen = (-token) - 1L;
        ContainerEntry e = findContainer(container);
        if (e != null && (e.gen & 0xFFFF_FFFFL) == expectedGen) {
            long now = System.nanoTime();
            e.contentsWeight = weight;
            e.contentsItemSize = itemSize;
            e.contentsTimeNs = now;
            e.contentsValid = true;
            if ((e.gen & 0xFFFF_FFFFL) != expectedGen) {
                e.contentsValid = false;
            }
            e.lastTouchNs = now;
        }
        return weight;
    }

    public static long beginCapacityWeight(Object container, int itemSize) {
        if (WEIGHT_TTL_NS <= 0L || container == null) {
            return Long.MIN_VALUE;
        }
        long now = System.nanoTime();
        ContainerEntry e = findContainer(container);
        if (e != null && e.capacityValid && e.capacityItemSize == itemSize
            && (now - e.capacityTimeNs) < WEIGHT_TTL_NS) {
            e.lastTouchNs = now;
            CAPACITY_HITS.incrementAndGet();
            return Float.floatToRawIntBits(e.capacityWeight) & 0xFFFF_FFFFL;
        }
        CAPACITY_MISSES.incrementAndGet();
        if (e == null) {
            e = getOrCreateContainer(container, now);
        }
        return -((e.gen & 0xFFFF_FFFFL) + 1L);
    }

    public static float storeCapacityWeight(float weight, Object container, int itemSize, long token) {
        if (token == Long.MIN_VALUE || WEIGHT_TTL_NS <= 0L || container == null || Float.isNaN(weight)) {
            return weight;
        }
        long expectedGen = (-token) - 1L;
        ContainerEntry e = findContainer(container);
        if (e != null && (e.gen & 0xFFFF_FFFFL) == expectedGen) {
            long now = System.nanoTime();
            e.capacityWeight = weight;
            e.capacityItemSize = itemSize;
            e.capacityTimeNs = now;
            e.capacityValid = true;
            if ((e.gen & 0xFFFF_FFFFL) != expectedGen) {
                e.capacityValid = false;
            }
            e.lastTouchNs = now;
        }
        return weight;
    }

    private static void ensureReflection(Object container) {
        if (reflectionInit) {
            return;
        }
        synchronized (MyZombieTweaksRuntime.class) {
            if (reflectionInit) {
                return;
            }
            try {
                Class<?> containerCls = container.getClass();
                Field fContaining = containerCls.getField("containingItem");
                MethodHandles.Lookup lookup = MethodHandles.lookup();
                mhContainingItem = lookup.unreflectGetter(fContaining)
                    .asType(MethodType.methodType(Object.class, Object.class));

                Class<?> itemCls = fContaining.getType();
                Method mGetContainer = itemCls.getMethod("getContainer");
                mhItemContainer = lookup.unreflect(mGetContainer)
                    .asType(MethodType.methodType(Object.class, Object.class));
            } catch (Throwable ignored) {
                mhContainingItem = null;
                mhItemContainer = null;
            } finally {
                reflectionInit = true;
            }
        }
    }

    public static void invalidateContainer(Object container) {
        if (container == null || WEIGHT_TTL_NS <= 0L) {
            return;
        }
        ensureReflection(container);
        Object cur = container;
        MethodHandle getItem = mhContainingItem;
        MethodHandle getParent = mhItemContainer;
        for (int depth = 0; cur != null && depth < MAX_BUBBLE_DEPTH; depth++) {
            ContainerEntry e = findContainer(cur);
            if (e != null) {
                e.contentsValid = false;
                e.capacityValid = false;
                e.gen = e.gen + 1;
            }
            INVALIDATIONS.incrementAndGet();
            if (getItem == null || getParent == null) {
                break;
            }
            try {
                Object containingItem = getItem.invokeExact(cur);
                if (containingItem == null) {
                    break;
                }
                Object next = getParent.invokeExact(containingItem);
                if (next == cur) {
                    break;
                }
                cur = next;
            } catch (Throwable ignored) {
                break;
            }
        }
    }

    private static int favBucket(Object scriptItem, Object player) {
        int h = System.identityHashCode(scriptItem) * 31 + System.identityHashCode(player);
        return (h ^ (h >>> 16)) & FAV_MASK;
    }

    public static int tryGetFavRecipe(Object scriptItem, Object player) {
        if (FAV_TTL_NS <= 0L || scriptItem == null || player == null) {
            return -1;
        }
        long now = System.nanoTime();
        int idx = favBucket(scriptItem, player);
        FavEntry e0 = FAV_WAY0[idx];
        if (e0 != null && e0.scriptItemRef.get() == scriptItem && e0.playerRef.get() == player
            && (now - e0.timeNs) < FAV_TTL_NS) {
            e0.lastTouchNs = now;
            FAV_HITS.incrementAndGet();
            return e0.value ? 1 : 0;
        }
        FavEntry e1 = FAV_WAY1[idx];
        if (e1 != null && e1.scriptItemRef.get() == scriptItem && e1.playerRef.get() == player
            && (now - e1.timeNs) < FAV_TTL_NS) {
            e1.lastTouchNs = now;
            FAV_HITS.incrementAndGet();
            return e1.value ? 1 : 0;
        }
        FAV_MISSES.incrementAndGet();
        return -1;
    }

    public static boolean storeFavRecipe(boolean value, Object scriptItem, Object player) {
        if (FAV_TTL_NS <= 0L || scriptItem == null || player == null) {
            return value;
        }
        long now = System.nanoTime();
        int idx = favBucket(scriptItem, player);
        FavEntry e0 = FAV_WAY0[idx];
        if (e0 != null && e0.scriptItemRef.get() == scriptItem && e0.playerRef.get() == player) {
            e0.value = value;
            e0.timeNs = now;
            e0.lastTouchNs = now;
            return value;
        }
        FavEntry e1 = FAV_WAY1[idx];
        if (e1 != null && e1.scriptItemRef.get() == scriptItem && e1.playerRef.get() == player) {
            e1.value = value;
            e1.timeNs = now;
            e1.lastTouchNs = now;
            return value;
        }
        FavEntry fresh = new FavEntry(scriptItem, player, value, now);
        if (e0 == null || e0.scriptItemRef.get() == null || e0.playerRef.get() == null) {
            FAV_WAY0[idx] = fresh;
        } else if (e1 == null || e1.scriptItemRef.get() == null || e1.playerRef.get() == null) {
            FAV_WAY1[idx] = fresh;
        } else if (e0.lastTouchNs <= e1.lastTouchNs) {
            FAV_WAY0[idx] = fresh;
        } else {
            FAV_WAY1[idx] = fresh;
        }
        return value;
    }

    private static void ensureContainerIdReflection(Object containerId) {
        if (cidReflectionInit) {
            return;
        }
        synchronized (MyZombieTweaksRuntime.class) {
            if (cidReflectionInit) {
                return;
            }
            try {
                Class<?> cidCls = containerId.getClass();
                ClassLoader cl = cidCls.getClassLoader();
                Class<?> gameClientCls = Class.forName("zombie.network.GameClient", false, cl);
                Class<?> isoPlayerCls = Class.forName("zombie.characters.IsoPlayer", false, cl);
                Class<?> isoWorldCls = Class.forName("zombie.iso.IsoWorld", false, cl);
                Class<?> isoCellCls = Class.forName("zombie.iso.IsoCell", false, cl);
                Class<?> isoSquareCls = Class.forName("zombie.iso.IsoGridSquare", false, cl);
                Class<?> worldObjCls = Class.forName("zombie.iso.objects.IsoWorldInventoryObject", false, cl);
                Class<?> invItemCls = Class.forName("zombie.inventory.InventoryItem", false, cl);
                Class<?> invContainerCls = Class.forName("zombie.inventory.types.InventoryContainer", false, cl);
                Class<?> itemContainerCls = Class.forName("zombie.inventory.ItemContainer", false, cl);
                Class<?> debugTypeCls = Class.forName("zombie.debug.DebugType", false, cl);
                Class<?> debugLogCls = Class.forName("zombie.debug.DebugLog", false, cl);

                fGameClientClient = gameClientCls.getField("client");
                fCidPlayer = cidCls.getField("player");
                fCidWorldItemId = cidCls.getField("worldItemId");
                fCidX = cidCls.getField("x");
                fCidY = cidCls.getField("y");
                fCidZ = cidCls.getField("z");
                mConnGetPlayer = fCidPlayer.getType().getMethod("getPlayer");
                mPlayerIsLocal = isoPlayerCls.getMethod("isLocalPlayer");
                mPlayerGetSquare = isoPlayerCls.getMethod("getCurrentSquare");
                mPlayerGetInventory = isoPlayerCls.getMethod("getInventory");
                fIsoPlayerPlayers = isoPlayerCls.getField("players");
                fIsoWorldInstance = isoWorldCls.getField("instance");
                fIsoWorldCurrentCell = isoWorldCls.getField("currentCell");
                mCellGetGridSquare = isoCellCls.getMethod("getGridSquare", int.class, int.class, int.class);
                mSquareGetX = isoSquareCls.getMethod("getX");
                mSquareGetY = isoSquareCls.getMethod("getY");
                mSquareGetZ = isoSquareCls.getMethod("getZ");
                mSquareGetWorldObjects = isoSquareCls.getMethod("getWorldObjects");
                mWorldObjGetItem = worldObjCls.getMethod("getItem");
                mItemGetId = invItemCls.getMethod("getID");
                clsInventoryContainer = invContainerCls;
                mInvContainerGetContainer = invContainerCls.getMethod("getItemContainer");
                mContainerGetItemRec = itemContainerCls.getMethod("getItemWithIDRecursiv", int.class);
                mDebugTypeError = debugTypeCls.getMethod("error", String.class, Object[].class);
                mDebugLogLog = debugLogCls.getMethod("log", String.class);
                cidReflectionReady = true;
            } catch (Throwable ignored) {
                cidReflectionReady = false;
            } finally {
                cidReflectionInit = true;
            }
        }
    }

    private static void invokeDebugTypeError(Object debugType, String fmt, Object[] args) {
        if (debugType == null) {
            return;
        }
        try {
            Method m = mDebugTypeError;
            if (m == null) {
                m = debugType.getClass().getMethod("error", String.class, Object[].class);
            }
            m.invoke(debugType, fmt, args);
        } catch (Throwable ignored) {
        }
    }

    private static void invokeDebugLog(String msg) {
        try {
            Method m = mDebugLogLog;
            if (m != null) {
                m.invoke(null, msg);
            }
        } catch (Throwable ignored) {
        }
    }

    private static Object findWorldBagOnSquare(Object sq, int targetId) throws Throwable {
        if (sq == null) {
            return null;
        }
        List<?> worldObjects = (List<?>) mSquareGetWorldObjects.invoke(sq);
        if (worldObjects == null) {
            return null;
        }
        for (int i = 0; i < worldObjects.size(); i++) {
            Object wo = worldObjects.get(i);
            if (wo == null) {
                continue;
            }
            Object item = mWorldObjGetItem.invoke(wo);
            if (item == null || !clsInventoryContainer.isInstance(item)) {
                continue;
            }
            Object bagContainer = mInvContainerGetContainer.invoke(item);
            if (bagContainer == null) {
                continue;
            }
            if (((Integer) mItemGetId.invoke(item)).intValue() == targetId) {
                return bagContainer;
            }
            Object nested = mContainerGetItemRec.invoke(bagContainer, targetId);
            if (nested != null && clsInventoryContainer.isInstance(nested)) {
                return mInvContainerGetContainer.invoke(nested);
            }
        }
        return null;
    }

    private static Object currentCell() {
        try {
            Object world = fIsoWorldInstance.get(null);
            return world != null ? fIsoWorldCurrentCell.get(world) : null;
        } catch (Throwable ignored) {
            return null;
        }
    }

    // Center square first (no cell lookup needed), then the ring around it.
    private static Object findWorldBagNear(Object centerSq, int cx, int cy, int cz, int radius, int targetId) throws Throwable {
        Object found = findWorldBagOnSquare(centerSq, targetId);
        if (found != null) {
            return found;
        }
        Object cell = currentCell();
        if (cell == null) {
            return null;
        }
        for (int dy = -radius; dy <= radius; dy++) {
            for (int dx = -radius; dx <= radius; dx++) {
                if (centerSq != null && dx == 0 && dy == 0) {
                    continue;
                }
                found = findWorldBagOnSquare(mCellGetGridSquare.invoke(cell, cx + dx, cy + dy, cz), targetId);
                if (found != null) {
                    return found;
                }
            }
        }
        return null;
    }

    public static Object recoverMissingInventoryContainer(Object debugType, String fmt, Object[] args, Object containerId) {
        if (containerId == null) {
            invokeDebugTypeError(debugType, fmt, args);
            return null;
        }
        ensureContainerIdReflection(containerId);
        if (!cidReflectionReady) {
            invokeDebugTypeError(debugType, fmt, args);
            return null;
        }
        try {
            if (!fGameClientClient.getBoolean(null)) {
                invokeDebugTypeError(debugType, fmt, args);
                return null;
            }
            Object connPlayer = fCidPlayer.get(containerId);
            Object isoPlayer = connPlayer != null ? mConnGetPlayer.invoke(connPlayer) : null;
            if (isoPlayer == null || !((Boolean) mPlayerIsLocal.invoke(isoPlayer)).booleanValue()) {
                REMOTE_CONTAINER_SUPPRESSED.incrementAndGet();
                return null;
            }
            int worldItemId = fCidWorldItemId.getInt(containerId);
            Object sq = mPlayerGetSquare.invoke(isoPlayer);
            if (sq != null) {
                int px = ((Integer) mSquareGetX.invoke(sq)).intValue();
                int py = ((Integer) mSquareGetY.invoke(sq)).intValue();
                int pz = ((Integer) mSquareGetZ.invoke(sq)).intValue();
                Object recovered = findWorldBagNear(sq, px, py, pz, 2, worldItemId);
                if (recovered != null) {
                    CONTAINER_RECOVERED.incrementAndGet();
                    return recovered;
                }
            }
        } catch (Throwable ignored) {
        }
        invokeDebugTypeError(debugType, fmt, args);
        return null;
    }

    public static Object recoverMissingWorldContainer(String msg, Object containerId) {
        if (containerId == null) {
            invokeDebugLog(msg);
            return null;
        }
        ensureContainerIdReflection(containerId);
        if (!cidReflectionReady) {
            invokeDebugLog(msg);
            return null;
        }
        try {
            if (!fGameClientClient.getBoolean(null)) {
                invokeDebugLog(msg);
                return null;
            }
            int worldItemId = fCidWorldItemId.getInt(containerId);
            Object[] players = (Object[]) fIsoPlayerPlayers.get(null);
            if (players != null) {
                for (Object p : players) {
                    if (p == null) {
                        continue;
                    }
                    Object inv = mPlayerGetInventory.invoke(p);
                    if (inv == null) {
                        continue;
                    }
                    Object found = mContainerGetItemRec.invoke(inv, worldItemId);
                    if (found != null && clsInventoryContainer.isInstance(found)) {
                        Object recovered = mInvContainerGetContainer.invoke(found);
                        if (recovered != null) {
                            CONTAINER_RECOVERED.incrementAndGet();
                            return recovered;
                        }
                    }
                }
            }
            {
                int x = fCidX.getInt(containerId);
                int y = fCidY.getInt(containerId);
                int z = fCidZ.getByte(containerId);
                Object recovered = findWorldBagNear(null, x, y, z, 1, worldItemId);
                if (recovered != null) {
                    CONTAINER_RECOVERED.incrementAndGet();
                    return recovered;
                }
            }
        } catch (Throwable ignored) {
        }
        invokeDebugLog(msg);
        return null;
    }
}
