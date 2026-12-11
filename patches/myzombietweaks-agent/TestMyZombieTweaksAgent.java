import java.lang.reflect.Field;
import java.util.ArrayList;
import sun.misc.Unsafe;
import zombie.characters.BodyDamage.BodyDamage;
import zombie.inventory.InventoryItem;
import zombie.inventory.ItemContainer;
import zombie.inventory.types.InventoryContainer;

public final class TestMyZombieTweaksAgent {
    private static Unsafe unsafe;

    private static Unsafe getUnsafe() throws Exception {
        if (unsafe == null) {
            Field f = Unsafe.class.getDeclaredField("theUnsafe");
            f.setAccessible(true);
            unsafe = (Unsafe) f.get(null);
        }
        return unsafe;
    }

    private static void assertEq(String name, float expected, float actual) {
        if (Math.abs(expected - actual) > 0.01f) {
            throw new AssertionError(name + ": expected " + expected + ", got " + actual);
        }
    }

    private static void assertTrue(String name, boolean cond) {
        if (!cond) {
            throw new AssertionError(name + ": assertion failed");
        }
    }

    private static void setField(Class<?> cls, Object obj, String name, Object val) throws Exception {
        Field f = cls.getDeclaredField(name);
        f.setAccessible(true);
        f.set(obj, val);
    }

    private static void setFloatField(Class<?> cls, Object obj, String name, float val) throws Exception {
        Field f = cls.getDeclaredField(name);
        f.setAccessible(true);
        f.setFloat(obj, val);
    }

    private static void setBoolField(Class<?> cls, Object obj, String name, boolean val) throws Exception {
        Field f = cls.getDeclaredField(name);
        f.setAccessible(true);
        f.setBoolean(obj, val);
    }

    private static InventoryItem makeItem(float weight) throws Exception {
        InventoryItem item = (InventoryItem) getUnsafe().allocateInstance(InventoryItem.class);
        setField(InventoryItem.class, item, "name", "TestItem");
        setFloatField(InventoryItem.class, item, "actualWeight", weight);
        setFloatField(InventoryItem.class, item, "weight", weight);
        setBoolField(InventoryItem.class, item, "customWeight", true);
        return item;
    }

    private static InventoryContainer makeBag(float ownWeight) throws Exception {
        InventoryContainer bag = (InventoryContainer) getUnsafe().allocateInstance(InventoryContainer.class);
        setField(InventoryItem.class, bag, "name", "TestBag");
        setFloatField(InventoryItem.class, bag, "actualWeight", ownWeight);
        setFloatField(InventoryItem.class, bag, "weight", ownWeight);
        setBoolField(InventoryItem.class, bag, "customWeight", true);
        ItemContainer c = new ItemContainer();
        c.containingItem = bag;
        setField(InventoryContainer.class, bag, "container", c);
        return bag;
    }

    public static void main(String[] args) throws Exception {
        // 1. Force verification of all 3 patched classes under -Xverify:all
        Class<?> bd = BodyDamage.class;
        Class<?> ic = ItemContainer.class;
        Class<?> ii = InventoryItem.class;
        System.out.println("Loaded & verified classes: " + bd.getSimpleName() + ", " + ic.getSimpleName() + ", " + ii.getSimpleName());

        // 2. Build nested container tree: outer -> innerA (4300 items) + innerB (500 items)
        ItemContainer outer = new ItemContainer();
        InventoryContainer bagA = makeBag(1.0f);
        InventoryContainer bagB = makeBag(2.0f);
        ItemContainer innerA = bagA.getInventory();
        ItemContainer innerB = bagB.getInventory();

        ArrayList<InventoryItem> itemsA = innerA.getItems();
        for (int i = 0; i < 4300; i++) {
            InventoryItem it = makeItem(0.125f);
            setField(InventoryItem.class, it, "container", innerA);
            itemsA.add(it);
        }
        ArrayList<InventoryItem> itemsB = innerB.getItems();
        for (int i = 0; i < 500; i++) {
            InventoryItem it = makeItem(0.25f);
            setField(InventoryItem.class, it, "container", innerB);
            itemsB.add(it);
        }
        setField(InventoryItem.class, bagA, "container", outer);
        setField(InventoryItem.class, bagB, "container", outer);
        outer.getItems().add(bagA);
        outer.getItems().add(bagB);

        // Warm-up + initial compute:
        // innerA = 4300 * 0.125 = 537.5
        // innerB = 500 * 0.25 = 125.0
        // outer = (1.0 + 537.5) + (2.0 + 125.0) = 665.5
        float w1 = outer.getCapacityWeight();
        assertEq("initial outer weight", 665.5f, w1);

        // 3. Repeated reads should hit cache (simulate 1 second @ 144 FPS * 4 calls/frame = 576 calls)
        long hitsBefore = MyZombieTweaksRuntime.getContentsHits();
        long missesBefore = MyZombieTweaksRuntime.getContentsMisses();
        long t0 = System.nanoTime();
        for (int i = 0; i < 576; i++) {
            float w = outer.getCapacityWeight();
            assertEq("cached outer weight", 665.5f, w);
        }
        long elapsedUs = (System.nanoTime() - t0) / 1000L;
        long hitsAfter = MyZombieTweaksRuntime.getContentsHits();
        long missesAfter = MyZombieTweaksRuntime.getContentsMisses();
        System.out.println("576 calls on 4800-item nested tree took " + elapsedUs + " us (hits+="
            + (hitsAfter - hitsBefore) + ", misses+=" + (missesAfter - missesBefore) + ")");
        if (MyZombieTweaksRuntime.getWeightTtlMs() > 0) {
            assertTrue("expected 576 cache hits", (hitsAfter - hitsBefore) == 576);
            assertTrue("expected 0 misses during burst", (missesAfter - missesBefore) == 0);
        }

        // 4. Mutating an item inside innerA via setActualWeight bubbles invalidation to innerA AND outer,
        //    while sibling innerB remains cached!
        long bHitsBefore = MyZombieTweaksRuntime.getContentsHits();
        InventoryItem firstA = itemsA.get(0);
        firstA.setActualWeight(10.125f); // +10.0f
        float wAfterMut = outer.getCapacityWeight();
        assertEq("after setActualWeight inside innerA", 675.5f, wAfterMut);
        if (MyZombieTweaksRuntime.getWeightTtlMs() > 0) {
            assertTrue("sibling bagB should hit cache on outer rebuild",
                MyZombieTweaksRuntime.getContentsHits() > bHitsBefore);
        }

        // 5. Direct items.add bypass is caught immediately via itemSize check on innerA
        InventoryItem extra = makeItem(5.0f);
        setField(InventoryItem.class, extra, "container", innerA);
        itemsA.add(extra);
        assertEq("direct list add caught on innerA", 552.5f, innerA.getContentsWeight());

        // 6. Direct field mutation without setter (e.g. passive rotting/wetness) caught after TTL
        if (MyZombieTweaksRuntime.getWeightTtlMs() > 0 && MyZombieTweaksRuntime.getWeightTtlMs() <= 100) {
            setFloatField(InventoryItem.class, extra, "actualWeight", 15.0f); // +10.0f without setter
            Thread.sleep(MyZombieTweaksRuntime.getWeightTtlMs() + 30L);
            assertEq("passive field mutation caught after TTL", 562.5f, innerA.getContentsWeight());
            assertEq("outer also sees passive change after TTL", 690.5f, outer.getCapacityWeight());
        }

        // 7. Verify ItemContainer.clear() bubbles invalidation to outer immediately
        innerB.clear();
        assertEq("after clear innerB", 0.0f, innerB.getContentsWeight());
        float expectedOuter = (MyZombieTweaksRuntime.getWeightTtlMs() > 0 && MyZombieTweaksRuntime.getWeightTtlMs() <= 100)
            ? 565.5f : 555.5f;
        assertEq("outer updated after innerB.clear bubble", expectedOuter, outer.getCapacityWeight());

        // 8. Verify InventoryItem.isFavouriteRecipeInput(null) / scriptItem == null doesn't crash
        assertTrue("null scriptItem returns false", !firstA.isFavouriteRecipeInput(null));

        System.out.println("ALL TESTS PASSED!");
    }
}
