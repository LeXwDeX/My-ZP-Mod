import java.lang.invoke.MethodHandle;
import java.lang.invoke.MethodHandles;
import java.lang.invoke.MethodType;
import java.lang.ref.WeakReference;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.Function;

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

    private static final AtomicLong NAMES_LOCALIZED = new AtomicLong();
    private static final AtomicLong NAMES_QUEUED = new AtomicLong();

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
            long named = NAMES_LOCALIZED.get(), queued = NAMES_QUEUED.get();
            if (ch + cm + kh + km + fh + fm + rec + sup + seen + skipped + named + queued > 0L) {
                say("[MyZombieTweaks] cache stats: contents=" + ch + "/" + (ch + cm)
                    + " capacity=" + kh + "/" + (kh + km)
                    + " favRecipe=" + fh + "/" + (fh + fm)
                    + " invalidations=" + INVALIDATIONS.get()
                    + " containerRecovered=" + rec
                    + " remoteSuppressed=" + sup
                    + " canSeeSuppressed=" + seen
                    + " characterSaveSkipped=" + skipped
                    + " namesLocalized=" + named
                    + " namesQueued=" + queued);
            }
        }, "MZT-CacheStats"));
    }

    private MyZombieTweaksRuntime() {
    }

    // ---- Resident Evil BOWs bosses (REZed) ----
    private static final long BOSS_STEADY_NS = 8_000_000_000L;   // after a flinch or a fall no flinch for this long
    private static final long BOSS_UPRIGHT_NS = 20_000_000_000L; // after a fall no fall for this long
    static java.util.function.LongSupplier bossClock = System::nanoTime;
    // creature -> { last flinch or fall, last fall }, 0 = never
    private static final Map<Object, long[]> BOSS_STATE = java.util.Collections.synchronizedMap(new java.util.WeakHashMap<>());

    // Most of its full health one melee hit can take; 0 = no boss.
    private static float bossCap(String kind) {
        return switch (kind == null ? "" : kind) {
            case "retyrant" -> 0.10f;
            case "relisa" -> 0.08f;
            case "reblacktiger" -> 0.15f;
            // these get up again with full health up to three times
            case "remrx", "reg1", "reg2", "reg3", "renemesis" -> 0.20f;
            default -> 0f;
        };
    }

    public static float bossMeleeCap(float cap, String kind) {
        float boss = bossCap(kind);
        return boss == 0f ? cap : cap > 0f ? Math.min(cap, boss) : boss;
    }

    private static boolean bossWithin(Object creature, String kind, int what, long pause) {
        if (bossCap(kind) == 0f) return false;
        long[] last = BOSS_STATE.get(creature);
        return last != null && last[what] != 0L && bossClock.getAsLong() - last[what] < pause;
    }

    public static boolean bossSteady(Object creature, String kind) {
        return bossWithin(creature, kind, 0, BOSS_STEADY_NS);
    }

    public static boolean bossUpright(Object creature, String kind) {
        return bossWithin(creature, kind, 1, BOSS_UPRIGHT_NS);
    }

    public static void bossFlinched(Object creature, String kind) {
        if (bossCap(kind) != 0f) BOSS_STATE.computeIfAbsent(creature, c -> new long[2])[0] = bossClock.getAsLong();
    }

    public static boolean bossStaggers(boolean staggers, Object creature, String kind) {
        if (!staggers || bossSteady(creature, kind)) return false;
        bossFlinched(creature, kind);
        return true;
    }

    public static boolean bossFalls(boolean falls, Object creature, String kind) {
        if (falls && bossCap(kind) != 0f) {
            bossFlinched(creature, kind);
            BOSS_STATE.get(creature)[1] = bossClock.getAsLong();
        }
        return falls;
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
            say("[MyZombieTweaks] IsoPlayer.checkCanSeeClient hit a NullPointerException (null sprite on a square in line of sight); treating as visible: " + error);
        }
    }

    // Called from ServerPlayerDB.serverUpdateNetworkCharacterInt when the serialized character is missing (the
    // engine could not write it into its buffer); the save is skipped so the previous DB row survives. Never throws.
    public static void noteSkippedCharacterSave(String username, String playerName) {
        try {
            long total = CHARACTER_SAVE_SKIPPED.incrementAndGet();
            warn("[MyZombieTweaks] character save skipped, serialized data missing (buffer == null); "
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

    // ------------------------------------------------------------------------------------------------
    // Item names (client only, 1.2.4)
    //
    // The server runs in English: ItemStatsPacket (every food update), InventoryItem.save/load (every transfer or
    // resync of an item with a baked name) and SyncItemFieldsPacket all push English names into items the client had
    // already localized. InventoryItem.setName and load call localizeItemName, so the English text is replaced at the
    // moment it is written:
    //   1. English default name of the item type  -> the client's own default name (originalName);
    //   2. (item type, English name) already solved by the Lua providers -> the remembered text;
    //   3. unknown -> kept, and queued once for the Lua providers (MZTL10nHook drains the queue on OnTick).
    // Lua is never called from here: load can run on a world streaming thread.
    // ------------------------------------------------------------------------------------------------
    static final int NAME_MEMO_LIMIT = 8192;
    static final int NAME_QUEUE_LIMIT = 4096;
    private static final boolean NAMES_ENABLED = !"0".equals(System.getProperty("mzt.localizeNames", "1").trim());
    private static final String NO_TRANSLATION = "\0";

    private record PendingName(WeakReference<Object> item, String raw) {
    }

    private static final ConcurrentHashMap<String, String> NAME_MEMO = new ConcurrentHashMap<>();
    private static final ConcurrentLinkedQueue<PendingName> NAME_QUEUE = new ConcurrentLinkedQueue<>();
    private static final AtomicInteger NAME_QUEUE_SIZE = new AtomicInteger();
    private static volatile Map<String, String> enItemNames;
    // English fragment -> client text source: "I" item type, "R" recipe id, "T" translation key.
    private static volatile Map<String, String> enItemReverse = Map.of();
    private static volatile Map<String, String> enTextReverse = Map.of();
    private static Method mTranslatorItemName;
    private static Method mTranslatorRecipeName;
    private static Method mTranslatorText;
    private static volatile boolean nameHooksInstalled;
    private static volatile boolean nameBridgeReady;
    private static MethodHandle mhNameIsClient;
    private static MethodHandle mhItemOriginalName;
    private static MethodHandle mhItemFullType;

    public static void noteNameHooksInstalled() {
        nameHooksInstalled = true;
    }

    public static long getNamesLocalized() { return NAMES_LOCALIZED.get(); }
    public static long getNamesQueued() { return NAMES_QUEUED.get(); }

    // Same idea as MZTL10n.hasCJK: any CJK character means the name is already Chinese.
    private static boolean hasCjk(String text) {
        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);
            if (c >= '\u4000' && c <= '\u9fff') {
                return true;
            }
        }
        return false;
    }

    public static String localizeItemName(Object item, String raw) {
        if (!nameBridgeReady || raw == null || raw.isEmpty()) {
            return raw;
        }
        try {
            if (!(boolean) mhNameIsClient.invokeExact()) {
                return raw;
            }
            String original = (String) mhItemOriginalName.invokeExact(item);
            if (raw.equals(original) || hasCjk(raw)) {
                return raw;
            }
            String fullType = (String) mhItemFullType.invokeExact(item);
            if (fullType == null) {
                return raw;
            }
            if (original != null && !original.isEmpty()) {
                Map<String, String> english = enItemNames;
                if ((english != null && raw.equals(english.get(fullType))) || raw.equals(fullType)) {
                    NAMES_LOCALIZED.incrementAndGet();
                    return original;
                }
            }
            String known = NAME_MEMO.get(nameKey(fullType, raw));
            if (known != null) {
                if (known.equals(NO_TRANSLATION)) {
                    return raw;
                }
                NAMES_LOCALIZED.incrementAndGet();
                return known;
            }
            if (NAME_QUEUE_SIZE.get() < NAME_QUEUE_LIMIT) {
                NAME_QUEUE_SIZE.incrementAndGet();
                NAME_QUEUE.add(new PendingName(new WeakReference<>(item), raw));
                NAMES_QUEUED.incrementAndGet();
            }
        } catch (Throwable ignored) {
        }
        return raw;
    }

    private static String nameKey(String fullType, String raw) {
        return fullType + '\0' + raw;
    }

    static Object[] pollPendingName() {
        PendingName next;
        while ((next = NAME_QUEUE.poll()) != null) {
            NAME_QUEUE_SIZE.decrementAndGet();
            Object item = next.item().get();
            if (item != null) {
                return new Object[] {item, next.raw()};
            }
        }
        return null;
    }

    // text == null: the providers have no translation for this name, do not queue it again.
    static void rememberName(Object item, String raw, String text) throws Throwable {
        if (item == null || raw == null || hasCjk(raw)) {
            return;
        }
        String fullType = (String) mhItemFullType.invokeExact(item);
        if (fullType == null) {
            return;
        }
        if (NAME_MEMO.size() >= NAME_MEMO_LIMIT) {
            NAME_MEMO.clear();
        }
        NAME_MEMO.put(nameKey(fullType, raw), text == null || text.isEmpty() ? NO_TRANSLATION : text);
    }

    // English default names exactly as the server resolves them: the engine's own loader, base game then active mods.
    static synchronized boolean prepareEnglishNames() {
        if (enItemNames != null) {
            return true;
        }
        long start = System.nanoTime();
        Map<String, String> names = new HashMap<>(16384);
        Map<String, String> items = new HashMap<>(16384);
        Map<String, String> texts = new HashMap<>(32768);
        String problem = null;
        try {
            Class<?> translator = Class.forName("zombie.core.Translator");
            Class<?> language = Class.forName("zombie.core.Language");
            Class<?> fileSystem = Class.forName("zombie.ZomboidFileSystem");
            Method fromFile = translator.getDeclaredMethod("tryFillMapFromFile",
                String.class, String.class, Map.class, language, Function.class);
            Method fromMods = translator.getDeclaredMethod("tryFillMapFromMods", String.class, Map.class, language);
            fromFile.setAccessible(true);
            fromMods.setAccessible(true);
            Object english = translator.getMethod("getDefaultLanguage").invoke(null);
            Field instance = fileSystem.getDeclaredField("instance");
            instance.setAccessible(true);
            Field base = fileSystem.getDeclaredField("base");
            base.setAccessible(true);
            Object folder = base.get(instance.get(null));
            Field canonical = folder.getClass().getDeclaredField("canonicalFile");
            canonical.setAccessible(true);
            String root = ((java.io.File) canonical.get(folder)).getPath();
            fromFile.invoke(null, root, "ItemName", names, english, Function.identity());
            fromMods.invoke(null, "ItemName", names, english);
            for (Map.Entry<String, String> entry : new java.util.TreeMap<>(names).entrySet()) {
                items.putIfAbsent(entry.getValue(), "I" + entry.getKey());
            }
            mTranslatorItemName = translator.getMethod("getItemNameFromFullType", String.class);
            mTranslatorRecipeName = translator.getMethod("getRecipeName", String.class);
            mTranslatorText = translator.getMethod("getTextOrNull", String.class, Object[].class);
            for (String category : List.of("IG_UI", "Print_Media", "Print_Text", "Recipes", "ContextMenu")) {
                Map<String, String> part = new HashMap<>();
                fromFile.invoke(null, root, category, part, english, Function.identity());
                fromMods.invoke(null, category, part, english);
                String kind = category.equals("Recipes") ? "R" : "T";
                for (Map.Entry<String, String> entry : new java.util.TreeMap<>(part).entrySet()) {
                    String text = entry.getValue();
                    if (text != null && text.length() >= 2 && text.length() <= 160 && text.indexOf('%') < 0) {
                        String source = kind + entry.getKey();
                        // The same English text under several keys: the first one that has a Chinese text wins.
                        String known = texts.putIfAbsent(text, source);
                        if (known != null && translate(known) == null) {
                            texts.put(text, source);
                        }
                    }
                }
            }
        } catch (Throwable error) {
            Throwable cause = error.getCause() != null ? error.getCause() : error;
            problem = cause.toString();
        }
        enItemReverse = items;
        enTextReverse = texts;
        enItemNames = names;
        say("[MyZombieTweaks] English item names: " + names.size() + " (+" + texts.size() + " texts) loaded in "
            + (System.nanoTime() - start) / 1_000_000L + " ms" + (problem == null ? "" : " (incomplete: " + problem + ")"));
        return true;
    }

    // Client text of one English fragment (an item name, or a title / place / job / recipe the engine put into a baked
    // name). null when the fragment is unknown or has no Chinese text.
    static String localText(String english, boolean itemsOnly) throws Exception {
        String source = (itemsOnly ? enItemReverse : enTextReverse).get(english);
        return source == null ? null : translate(source);
    }

    private static String translate(String source) throws Exception {
        String key = source.substring(1);
        Object text = switch (source.charAt(0)) {
            case 'I' -> mTranslatorItemName.invoke(null, key);
            case 'R' -> mTranslatorRecipeName.invoke(null, key);
            default -> mTranslatorText.invoke(null, key, new Object[0]);
        };
        return text instanceof String result && hasCjk(result) ? result : null;
    }

    // The game gives mains power to rooms of the map only: not to open ground, rooms built by players, or "derelict" rooms.
    // Here every square has it while the town has power. Asked many times per frame, so the answer is kept for a second.
    private static final boolean MAINS = !"0".equals(System.getProperty("mzt.mainsEverywhere"));
    private static final long MAINS_KEEP_NANOS = 1_000_000_000L;

    private record Mains(boolean on, long at) { }

    private static volatile Mains mains;
    private static Method mainsOptions, mainsGrid;
    private static boolean mainsWarned;

    public static boolean mainsEverywhere() {
        if (!MAINS) return false;
        Mains last = mains;
        long now = System.nanoTime();
        if (last == null || now - last.at >= MAINS_KEEP_NANOS) mains = last = new Mains(readMains(), now);
        return last.on;
    }

    private static synchronized boolean readMains() {
        try {
            if (mainsGrid == null) {
                Class<?> options = Class.forName("zombie.SandboxOptions");
                mainsOptions = options.getMethod("getInstance");
                mainsGrid = options.getMethod("doesPowerGridExist");
            }
            return (Boolean) mainsGrid.invoke(mainsOptions.invoke(null));
        } catch (ReflectiveOperationException | RuntimeException | LinkageError error) { // asked again in a second
            if (!mainsWarned) warn("[MyZombieTweaks] Cannot tell whether the town has power, the game's own rule applies: " + error);
            mainsWarned = true;
            return false;
        }
    }

    // AnruisiTown moved the army base house 3 squares south on its map, but the house in our saved world stands where it was
    // built. The game reads the rooms from the map, so the northern rooms of the saved house were no rooms at all: no light
    // switch worked there. These are the rooms of that house on the map ("level:x,y,w,h;..."); exactly these are moved back.
    // A room the author changes again is left as it is on the map. Remove this when the world is reset.
    private static final int BASE_SHIFT = -3;
    private static final java.util.Set<String> BASE_ROOMS = java.util.Set.of(
        "-1:12349,11663,2,2;12348,11665,3,2;", "-1:12343,11665,2,2;", "-1:12338,11665,4,2;", "-1:12338,11667,2,2;",
        "-1:12340,11667,2,2;", "-1:12338,11662,1,1;", "-1:12339,11662,1,1;", "-1:12338,11663,1,1;", "-1:12339,11663,1,1;",
        "-1:12338,11664,1,1;", "-1:12339,11664,1,1;", "-1:12338,11655,11,7;12340,11662,9,3;",
        "0:12338,11658,8,4;", "0:12348,11658,3,4;", "0:12346,11659,2,2;", "0:12338,11662,1,1;", "0:12339,11662,1,1;",
        "0:12338,11663,1,1;", "0:12339,11663,1,1;", "0:12338,11664,1,1;", "0:12339,11664,1,1;",
        "0:12343,11655,5,3;12346,11658,2,1;", "0:12346,11661,2,1;12340,11662,8,3;", "0:12338,11655,5,3;");
    private static final java.util.concurrent.atomic.AtomicInteger baseRoomsMoved = new java.util.concurrent.atomic.AtomicInteger();
    private static volatile boolean baseRoomsOff = "0".equals(System.getProperty("mzt.baseRooms"));

    // Called for every room while the map loads (several loader threads), before its bounds and ids are computed.
    public static void alignRoom(Object room) {
        if (baseRoomsOff) return;
        try {
            Class<?> type = room.getClass();
            java.util.List<?> rects = (java.util.List<?>) type.getField("rects").get(room);
            if (rects.isEmpty()) return;
            Class<?> rectType = rects.get(0).getClass();
            java.lang.reflect.Field x = rectType.getField("x"), y = rectType.getField("y");
            int firstX = x.getInt(rects.get(0)), firstY = y.getInt(rects.get(0));
            if (firstX < 12338 || firstX > 12351 || firstY < 11655 || firstY > 11668) return;
            StringBuilder key = new StringBuilder().append(type.getField("level").getInt(room)).append(':');
            for (Object rect : rects) {
                key.append(x.getInt(rect)).append(',').append(y.getInt(rect)).append(',').append(rectType.getField("w").getInt(rect))
                    .append(',').append(rectType.getField("h").getInt(rect)).append(';');
            }
            if (!BASE_ROOMS.contains(key.toString())) return;
            for (Object rect : rects) y.setInt(rect, y.getInt(rect) + BASE_SHIFT);
            // people live there: never fill it with zombies again as a house nobody has entered
            type.getField("explored").setBoolean(room, true);
            type.getField("doneSpawn").setBoolean(room, true);
            if (baseRoomsMoved.incrementAndGet() % BASE_ROOMS.size() == 0)
                say("[MyZombieTweaks] Anruisi base: " + BASE_ROOMS.size() + " rooms match the saved house again");
        } catch (ReflectiveOperationException | RuntimeException error) {
            baseRoomsOff = true;
            warn("[MyZombieTweaks] The rooms of the Anruisi base stay as on the map: " + error);
        }
    }

    static String englishName(Object item) throws Throwable {
        Map<String, String> english = enItemNames;
        String fullType = item == null ? null : (String) mhItemFullType.invokeExact(item);
        return english == null || fullType == null ? null : english.get(fullType);
    }

    // A zombie that Lua makes on a multiplayer client has no online id and no owner, so the game deletes it after a few
    // seconds as one the server forgot. With this computer as its owner it stays, moves and can be hit here. The server and
    // the other players do not know it. Zombies the server knows (online id set) are never touched.
    static boolean keepZombie(Object zombie) throws ReflectiveOperationException {
        Class<?> type = Class.forName("zombie.characters.IsoZombie");
        if (!type.isInstance(zombie) || !Class.forName("zombie.network.GameClient").getField("client").getBoolean(null)
            || ((Number) type.getMethod("getOnlineID").invoke(zombie)).intValue() != -1) return false;
        Class<?> simulator = Class.forName("zombie.popman.NetworkZombieSimulator");
        simulator.getMethod("becomeLocal", type).invoke(simulator.getMethod("getInstance").invoke(null), zombie);
        return true;
    }

    // The game's log cannot be written while some of its own classes are still loading: println then throws. Inside a class
    // transformer that would silently undo the patch, so such lines are kept and written when Lua starts.
    private static final java.util.Queue<String> LATE_LOG = new java.util.concurrent.ConcurrentLinkedQueue<>();

    static volatile boolean stairViewBroken; // a class of the stair view could not be patched: StairView stays off

    static void say(String text) {
        write(System.out, text);
    }

    static void warn(String text) {
        write(System.err, text);
    }

    private static void write(java.io.PrintStream log, String text) {
        try {
            log.println(text);
        } catch (Throwable notReady) {
            LATE_LOG.add(text);
        }
    }

    private static void writeLateLog() {
        for (int n = LATE_LOG.size(); n > 0; n--) say(LATE_LOG.poll() + " (logged late)");
    }

    // Called at the end of LuaManager.init(): every Lua reset gets a fresh bridge table and forgets cached names,
    // because the active mods and the language may have changed.
    public static void onLuaInit() {
        writeLateLog();
        Object bridge = null;
        try {
            // keepZombie is needed on every computer that plays, whatever happens to the names below
            if (!Class.forName("zombie.network.GameServer").getField("server").getBoolean(null)) bridge = newBridge();
        } catch (Throwable error) {
            warn("[MyZombieTweaks] MZTNative.keepZombie not installed, enemies of the lightsaber mod vanish: " + error);
        }
        try {
            nameBridgeReady = false;
            NAME_MEMO.clear();
            NAME_QUEUE.clear();
            NAME_QUEUE_SIZE.set(0);
            enItemNames = null;
            enItemReverse = Map.of();
            enTextReverse = Map.of();
            if (bridge == null || !NAMES_ENABLED || !nameHooksInstalled) {
                return;
            }
            MethodHandles.Lookup lookup = MethodHandles.lookup();
            Class<?> itemClass = Class.forName("zombie.inventory.InventoryItem");
            Field original = itemClass.getDeclaredField("originalName");
            original.setAccessible(true);
            mhNameIsClient = lookup.unreflectGetter(Class.forName("zombie.network.GameClient").getField("client"));
            mhItemOriginalName = lookup.unreflectGetter(original).asType(MethodType.methodType(String.class, Object.class));
            mhItemFullType = lookup.unreflect(itemClass.getMethod("getFullType"))
                .asType(MethodType.methodType(String.class, Object.class));

            Method rawset = Class.forName("se.krka.kahlua.vm.KahluaTable").getMethod("rawset", Object.class, Object.class);
            // poll last: the Lua side takes it as the sign that the names are complete
            for (String name : List.of("prepare", "remember", "text", "englishName", "poll")) {
                rawset.invoke(bridge, name, luaFunction(name));
            }
            nameBridgeReady = true;
        } catch (Throwable error) {
            warn("[MyZombieTweaks] MZTNative bridge not installed, Lua falls back to scanning: " + error);
        }
    }

    private static Object newBridge() throws Exception {
        Class<?> luaManager = Class.forName("zombie.Lua.LuaManager");
        Object bridge = Class.forName("se.krka.kahlua.vm.Platform").getMethod("newTable").invoke(luaManager.getField("platform").get(null));
        Method rawset = Class.forName("se.krka.kahlua.vm.KahluaTable").getMethod("rawset", Object.class, Object.class);
        rawset.invoke(bridge, "keepZombie", luaFunction("keepZombie"));
        rawset.invoke(luaManager.getField("env").get(null), "MZTNative", bridge);
        return bridge;
    }

    // prepare() -> true; poll() -> item, rawName | nil; remember(item, rawName, text | nil)
    // keepZombie(zombie) -> true when it now lives on this computer
    // text(english, itemsOnly) -> client text | nil; englishName(item) -> English default name of its type | nil
    private static Object luaFunction(String name) throws Exception {
        Class<?> functionType = Class.forName("se.krka.kahlua.vm.JavaFunction");
        Class<?> frameType = Class.forName("se.krka.kahlua.vm.LuaCallFrame");
        Method get = frameType.getMethod("get", int.class);
        Method push = frameType.getMethod("push", Object.class);
        Method push2 = frameType.getMethod("push", Object.class, Object.class);
        return Proxy.newProxyInstance(functionType.getClassLoader(), new Class<?>[] {functionType}, (proxy, method, args) -> {
            switch (method.getName()) {
                case "toString": return "MZTNative." + name;
                case "hashCode": return System.identityHashCode(proxy);
                case "equals": return proxy == args[0];
                default: break;
            }
            Object frame = args[0];
            int count = (Integer) args[1];
            try {
                if (name.equals("poll")) {
                    Object[] pending = pollPendingName();
                    return pending == null ? 0 : (Integer) push2.invoke(frame, pending[0], pending[1]);
                }
                if (name.equals("prepare")) {
                    return (Integer) push.invoke(frame, (Object) prepareEnglishNames());
                }
                if (name.equals("keepZombie")) {
                    return (Integer) push.invoke(frame, (Object) (count >= 1 && keepZombie(get.invoke(frame, 0))));
                }
                if (name.equals("text") || name.equals("englishName")) {
                    Object first = count >= 1 ? get.invoke(frame, 0) : null;
                    Object result = name.equals("englishName") ? englishName(first)
                        : first instanceof String english
                            ? localText(english, count >= 2 && Boolean.TRUE.equals(get.invoke(frame, 1))) : null;
                    return result == null ? 0 : (Integer) push.invoke(frame, result);
                }
                if (count >= 2 && get.invoke(frame, 1) instanceof String raw) {
                    rememberName(get.invoke(frame, 0), raw, count >= 3 && get.invoke(frame, 2) instanceof String text ? text : null);
                }
            } catch (Throwable error) {
                warn("[MyZombieTweaks] MZTNative." + name + " failed: " + error);
            }
            return 0;
        });
    }
}
