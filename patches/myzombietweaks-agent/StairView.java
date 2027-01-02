// Stair view: while you climb stairs and your head is above the next floor, that floor is drawn.
//
// Derived from Staircast 1.2.0 (https://github.com/copiumsawsed/pz-Staircast, commit ac99ae3, Workshop 3684713089)
// Copyright (c) 2026 copiumsawsed. Modified for MyZombieTweaks on 2027-01-02: plain Java agent hooks instead of
// ZombieBuddy patches, exact save and restore of the character, and a wait for PZ Optimization's vision thread.
//
// This file is free software: you can redistribute it and/or modify it under the terms of the GNU Lesser General
// Public License version 3 as published by the Free Software Foundation. It is distributed WITHOUT ANY WARRANTY.
// See licenses/LGPL-3.0.txt and licenses/GPL-3.0.txt next to this file, and META-INF/licenses/ in the jar.

import java.lang.reflect.Field;
import zombie.CombatManager;
import zombie.ZomboidFileSystem;
import zombie.characters.IsoGameCharacter;
import zombie.characters.IsoPlayer;
import zombie.core.math.PZMath;
import zombie.iso.IsoCamera;
import zombie.iso.IsoCell;
import zombie.iso.IsoGridSquare;
import zombie.iso.IsoMovingObject;
import zombie.iso.IsoObject;
import zombie.iso.IsoWorld;
import zombie.iso.SpriteDetails.IsoFlagType;
import zombie.iso.SpriteDetails.IsoObjectType;
import zombie.iso.Vector3;
import zombie.network.GameClient;

// The renderer draws the floor the camera character stands on. While the world is drawn, the character is put on the
// next floor; the character itself, its torch on the lower steps and everything outside drawing keep the real place.
// Every enter hook is paired with an exit hook in a finally block (MyZombieTweaksAgent.HookTransform).
public final class StairView {
    private static final float VIEWPOINT_HEIGHT = 0.55f;
    private static final float HEAD_JITTER = 0.02f;
    private static final float STEP_HEIGHT = 0.11f;

    private static final class View {
        int frame = -1;
        float x, y, z;              // where the character is put while drawing
        float headZ;
        boolean light;              // the torch lights the next floor as well
        IsoGridSquare square, roomSquare, realSquare;
    }

    private static final class Saved {
        IsoGameCharacter who;
        float x, y, z;
        IsoGridSquare square;
        boolean camera;
        float camX, camY, camZ;
        IsoGridSquare camSquare;
        int floor;                  // level that is drawn instead
        boolean light;
    }

    private static final View[] VIEWS = new View[4];
    private static Saved cell, players, lamp, trees, torch, light, mask, fx;
    private static Thread renderer;
    private static boolean failed;
    private static boolean announced;
    private static IsoCell checkedCell;
    private static boolean otherMod;
    private static Field fieldX, fieldY, fieldZ, fieldDrawWorld, fieldVisionJob;

    static {
        try {
            fieldX = open(IsoMovingObject.class, "x");
            fieldY = open(IsoMovingObject.class, "y");
            fieldZ = open(IsoMovingObject.class, "z");
            fieldDrawWorld = open(IsoWorld.class, "drawWorld");
        } catch (Throwable error) {
            fail(error);
        }
        try {
            fieldVisionJob = open(Class.forName("pzopt.VisPolyAsync", false, StairView.class.getClassLoader()), "job");
        } catch (Throwable notInstalled) {
            fieldVisionJob = null;
        }
    }

    private StairView() {
    }

    private static Field open(Class<?> owner, String name) throws Exception {
        Field field = owner.getDeclaredField(name);
        field.setAccessible(true);
        return field;
    }

    private static void fail(Throwable error) {
        if (failed) return;
        failed = true;
        MyZombieTweaksRuntime.warn("[MyZombieTweaks] Stair view switched off: " + error);
    }

    // The view of this frame, or null when nothing has to change.
    private static View view(int playerIndex) {
        if (failed || playerIndex < 0 || playerIndex >= VIEWS.length || Thread.currentThread() != renderer) return null;
        View view = VIEWS[playerIndex];
        return view != null && view.frame == IsoCamera.frameState.frameCount ? view : null;
    }

    private static Saved save(IsoGameCharacter who, boolean camera) {
        Saved saved = new Saved();
        saved.who = who;
        if (who != null) {
            saved.x = who.getX();
            saved.y = who.getY();
            saved.z = who.getZ();
            saved.square = who.getCurrentSquare();
        }
        if (camera) {
            IsoCamera.FrameState frame = IsoCamera.frameState;
            saved.camera = true;
            saved.camX = frame.camCharacterX;
            saved.camY = frame.camCharacterY;
            saved.camZ = frame.camCharacterZ;
            saved.camSquare = frame.camCharacterSquare;
        }
        return saved;
    }

    private static void restore(Saved saved) {
        if (saved == null) return;
        try {
            if (saved.camera) putCamera(saved.camX, saved.camY, saved.camZ, saved.camSquare);
            if (saved.who != null) put(saved.who, saved.x, saved.y, saved.z, saved.square);
        } catch (Throwable error) {
            fail(error);
        }
    }

    // Only the fields: setX/setZ would also move the last and next position.
    private static void put(IsoGameCharacter who, float x, float y, float z, IsoGridSquare square) throws Exception {
        fieldX.setFloat(who, x);
        fieldY.setFloat(who, y);
        fieldZ.setFloat(who, z);
        who.setCurrent(square);
    }

    private static void putCamera(float x, float y, float z, IsoGridSquare square) {
        IsoCamera.FrameState frame = IsoCamera.frameState;
        frame.camCharacterX = x;
        frame.camCharacterY = y;
        frame.camCharacterZ = z;
        frame.camCharacterSquare = square;
    }

    // The square above the steps belongs to no room; without one the renderer shows the floor from outside.
    private static void giveRoom(IsoGridSquare square, IsoGridSquare from) {
        if (square.room != null || from.room == null) return;
        square.room = from.room;
        square.roomId = from.getRoomID();
        if (square.has(IsoFlagType.exterior)) square.getProperties().unset(IsoFlagType.exterior);
    }

    // The original mods do the same job: leave it to them when one is active.
    private static boolean otherModActive() {
        IsoCell current = IsoWorld.instance.currentCell;
        if (current != checkedCell) {
            var ids = ZomboidFileSystem.instance.getModIDs();
            otherMod = ids.contains("Staircast") || ids.contains("PeekAView");
            checkedCell = current;
        }
        return otherMod;
    }

    // IsoWorld.renderInternal, start
    public static void world(IsoWorld world) {
        if (failed) return;
        try {
            if (MyZombieTweaksRuntime.stairViewBroken) {
                failed = true;
                return;
            }
            renderer = Thread.currentThread();
            look(world);
        } catch (Throwable error) {
            fail(error);
        }
    }

    private static void look(IsoWorld world) throws Exception {
        IsoCamera.FrameState frame = IsoCamera.frameState;
        IsoGameCharacter who = IsoCamera.getCameraCharacter();
        IsoGridSquare square = frame.camCharacterSquare;
        float z = frame.camCharacterZ;
        if (who == null || who != frame.camCharacter || square == null || frame.playerIndex < 0 || frame.playerIndex >= VIEWS.length
            || !square.HasElevatedFloor() || PZMath.fastfloor(z + VIEWPOINT_HEIGHT) < z
            || who.getVehicle() != null || !who.hasActiveModel()
            || !fieldDrawWorld.getBoolean(world) || otherModActive()) return;

        // Going up? The closer to the top, the wider the directions that count.
        boolean north = square.HasStairsNorth();
        float heading = PZMath.wrap(who.getLookAngleRadians() - (north ? PZMath.PI : PZMath.PI / 2f), PZMath.PI2);
        float cone = (PZMath.PI - PZMath.PI / 4) / 2 * (1 / VIEWPOINT_HEIGHT * PZMath.frac(z + VIEWPOINT_HEIGHT));
        if (heading > PZMath.PI + cone && heading < PZMath.PI2 - cone) return;

        boolean top = square.has(IsoObjectType.stairsTN) || square.has(IsoObjectType.stairsTW);
        boolean middle = square.has(IsoObjectType.stairsMN) || square.has(IsoObjectType.stairsMW);
        int steps = top ? 1 : middle ? 2 : 3;
        IsoCell map = who.getCell();
        IsoGridSquare landing = map.getGridSquare(square.x - (north ? 0 : steps), square.y - (north ? steps : 0), square.z + 1);
        if (landing == null) return;
        IsoGridSquare above = map.getGridSquare(square.x, square.y, square.z + 1);
        IsoGridSquare target = above != null ? above : landing;

        // Only what the character can see: the head has to be above the next floor.
        View view = VIEWS[frame.playerIndex];
        Vector3 head = new Vector3();
        CombatManager.getBoneWorldPos(who, "Bip01_Head", head);
        float headZ = head.z + 0.05f;
        float steadyZ = view != null && Math.abs(headZ - view.headZ) <= HEAD_JITTER ? view.headZ : headZ;
        if (PZMath.fastfloor(steadyZ) < target.z) return;

        if (view == null) VIEWS[frame.playerIndex] = view = new View();
        view.light = top && !(PZMath.fastfloor(z + STEP_HEIGHT) < target.z && zombieOnStairs(map, square));
        view.headZ = headZ;
        view.x = frame.camCharacterX;
        view.y = frame.camCharacterY;
        view.z = target.z;
        view.square = target;
        view.roomSquare = landing;
        view.realSquare = square;
        view.frame = frame.frameCount;
        if (!announced) {
            announced = true;
            MyZombieTweaksRuntime.say("[MyZombieTweaks] Stair view: drawing the next floor for the first time");
        }
    }

    // A torch moved to the next floor would leave a zombie on the steps in the dark.
    private static boolean zombieOnStairs(IsoCell map, IsoGridSquare square) {
        for (int y = square.y - 1; y <= square.y + 1; y++) {
            for (int x = square.x - 1; x <= square.x + 1; x++) {
                IsoGridSquare near = map.getGridSquare(x, y, square.z);
                if (near != null && near.HasStairs() && near.getZombie() != null) return true;
            }
        }
        return false;
    }

    // FBORenderCell.renderInternal
    public static void cellEnter() {
        try {
            View view = view(IsoCamera.frameState.playerIndex);
            if (view == null || cell != null) return;
            giveRoom(view.square, view.roomSquare);
            Saved saved = save(IsoCamera.frameState.camCharacter, true);
            saved.floor = view.square.z;
            saved.light = view.light;
            cell = saved;
            putCamera(view.x, view.y, view.z, view.square);
            put(cell.who, view.x, view.y, view.z, view.square);
        } catch (Throwable error) {
            fail(error);
        }
    }

    // FBORenderCell.renderTilesInternal and renderInternal: the floor is drawn, whatever comes first
    public static void cellExit() {
        if (cell == null || Thread.currentThread() != renderer) return;
        Saved saved = cell;
        cell = null;
        restore(saved);
    }

    // FBORenderCell.renderPlayers: the character is drawn on the steps
    public static void playersEnter() {
        try {
            if (failed || cell == null || Thread.currentThread() != renderer) return;
            waitForVision();
            players = save(cell.who, false);
            put(cell.who, cell.x, cell.y, cell.z, cell.square);
        } catch (Throwable error) {
            fail(error);
        }
    }

    public static void playersExit() {
        if (players == null || Thread.currentThread() != renderer) return;
        Saved saved = players;
        players = null;
        restore(saved);
    }

    // pzopt.TorchSource.renderFrame, only with PZ Optimization: its torch follows the same rule as the one of the game
    public static void lampEnter() {
        try {
            if (failed || cell == null || cell.light || Thread.currentThread() != renderer) return;
            waitForVision();
            lamp = save(cell.who, false);
            put(cell.who, cell.x, cell.y, cell.z, cell.square);
        } catch (Throwable error) {
            fail(error);
        }
    }

    public static void lampExit() {
        if (lamp == null || Thread.currentThread() != renderer) return;
        Saved saved = lamp;
        lamp = null;
        restore(saved);
    }

    // PZ Optimization works out the field of view on its own thread and reads the character and the camera there.
    private static void waitForVision() throws Exception {
        if (fieldVisionJob == null || fieldVisionJob.get(null) == null) return;
        long end = System.nanoTime() + 5_000_000L;
        while (fieldVisionJob.get(null) != null && System.nanoTime() < end) Thread.onSpinWait();
    }

    // FBORenderCell.isPotentiallyObscuringObject: everything on the next floor may be faded. Also asked by worker threads.
    public static boolean obscures(IsoObject object) {
        Saved drawing = cell;
        if (drawing == null || object == null || failed) return false;
        try {
            IsoGridSquare square = object.square;
            return square != null && square.z == drawing.floor && object.getSprite() != null;
        } catch (Throwable error) {
            fail(error);
            return false;
        }
    }

    // FBORenderTrees.init: trees are faded around the real place
    public static void treesEnter() {
        try {
            if (failed || cell == null || Thread.currentThread() != renderer) return;
            waitForVision();
            trees = save(null, true);
            putCamera(cell.camX, cell.camY, cell.camZ, cell.camSquare);
        } catch (Throwable error) {
            fail(error);
        }
    }

    public static void treesExit() {
        if (trees == null || Thread.currentThread() != renderer) return;
        Saved saved = trees;
        trees = null;
        restore(saved);
    }

    private static View lightView(IsoPlayer player, int playerIndex) {
        View view = view(playerIndex);
        return player != null && view != null && view.light ? view : null;
    }

    // LightingJNI.checkPlayerTorches(IsoPlayer, int): in multiplayer the other players keep their place
    public static void torchEnter(IsoPlayer player, int playerIndex) {
        try {
            if (failed || GameClient.client && player != IsoPlayer.getInstance()) return;
            View view = lightView(player, GameClient.client ? IsoPlayer.getPlayerIndex() : playerIndex);
            if (view == null) return;
            torch = save(player, false);
            put(player, view.x, view.y, view.z, torch.square);
        } catch (Throwable error) {
            fail(error);
        }
    }

    public static void torchExit() {
        if (torch == null || Thread.currentThread() != renderer) return;
        Saved saved = torch;
        torch = null;
        restore(saved);
    }

    // LightingJNI.updatePlayer(int)
    public static void lightEnter(int playerIndex) {
        try {
            if (view(playerIndex) == null) return;
            IsoPlayer player = IsoPlayer.players[playerIndex];
            View view = lightView(player, playerIndex);
            if (view == null) return;
            light = save(player, false);
            put(player, view.x, view.y, view.z, light.square);
        } catch (Throwable error) {
            fail(error);
        }
    }

    public static void lightExit() {
        if (light == null || Thread.currentThread() != renderer) return;
        Saved saved = light;
        light = null;
        restore(saved);
    }

    // WeatherFxMask.initMask
    public static void maskEnter() {
        try {
            View view = view(IsoCamera.frameState.playerIndex);
            if (view == null) return;
            giveRoom(view.square, view.roomSquare);
            mask = save(IsoCamera.frameState.camCharacter, false);
            put(mask.who, view.x, view.y, view.z, view.square);
        } catch (Throwable error) {
            fail(error);
        }
    }

    public static void maskExit() {
        if (mask == null || Thread.currentThread() != renderer) return;
        Saved saved = mask;
        mask = null;
        restore(saved);
    }

    // WeatherFxMask.renderFxMask(int): rain stays outside of the floor that is shown
    public static void fxEnter(int playerIndex) {
        try {
            View view = view(playerIndex);
            if (view == null || IsoPlayer.players[playerIndex] == null) return;
            giveRoom(view.square, view.roomSquare);
            giveRoom(view.square, view.realSquare);
            fx = save(IsoPlayer.players[playerIndex], false);
            put(fx.who, view.x, view.y, view.z, view.square);
        } catch (Throwable error) {
            fail(error);
        }
    }

    public static void fxExit() {
        if (fx == null || Thread.currentThread() != renderer) return;
        Saved saved = fx;
        fx = null;
        restore(saved);
    }
}