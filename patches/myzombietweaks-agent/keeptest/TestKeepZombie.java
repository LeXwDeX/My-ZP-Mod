import java.lang.reflect.Method;
import java.nio.file.Path;

/** MZTNative.keepZombie (jar 1.2.8). Usage: TestKeepZombie [GAME_JAR] - with the game jar the real names and types are looked up. */
public final class TestKeepZombie {
    private static void check(String name, boolean ok) {
        if (!ok) throw new AssertionError(name);
    }

    public static void main(String[] args) throws Exception {
        Method keep = Class.forName("MyZombieTweaksRuntime").getDeclaredMethod("keepZombie", Object.class);
        keep.setAccessible(true);
        Class<?> type = Class.forName("zombie.characters.IsoZombie");
        Object z = type.getConstructor().newInstance();
        check("a zombie of this computer is kept", (Boolean) keep.invoke(null, z) && "me".equals(type.getField("owner").get(z)));
        Object theirs = type.getConstructor().newInstance();
        type.getField("id").setShort(theirs, (short) 7);
        check("one of the server is left alone", !(Boolean) keep.invoke(null, theirs) && type.getField("owner").get(theirs) == null);
        check("nil and other things are left alone", !(Boolean) keep.invoke(null, (Object) null) && !(Boolean) keep.invoke(null, "x"));
        Class.forName("zombie.network.GameClient").getField("client").setBoolean(null, false);
        check("nothing in single player", !(Boolean) keep.invoke(null, type.getConstructor().newInstance()));
        if (args.length > 0) {
            try (var jar = new java.util.jar.JarFile(Path.of(args[0]).toFile())) {
                for (String[] want : new String[][] {
                    {"zombie/characters/IsoZombie", "getOnlineID", "()S"},
                    {"zombie/popman/NetworkZombieSimulator", "getInstance", "()Lzombie/popman/NetworkZombieSimulator;"},
                    {"zombie/popman/NetworkZombieSimulator", "becomeLocal", "(Lzombie/characters/IsoZombie;)V"}}) {
                    var model = java.lang.classfile.ClassFile.of().parse(jar.getInputStream(jar.getEntry(want[0] + ".class")).readAllBytes());
                    boolean found = model.methods().stream().anyMatch(m -> m.methodName().equalsString(want[1]) && m.methodType().equalsString(want[2])
                        && (m.flags().flagsMask() & 1) != 0);
                    while (!found && want[1].equals("getOnlineID") && model.superclass().isPresent()) {
                        model = java.lang.classfile.ClassFile.of().parse(jar.getInputStream(jar.getEntry(model.superclass().get().asInternalName() + ".class")).readAllBytes());
                        found = model.methods().stream().anyMatch(m -> m.methodName().equalsString("getOnlineID") && m.methodType().equalsString("()S"));
                        if (model.thisClass().asInternalName().equals("java/lang/Object")) break;
                    }
                    check("the game has " + want[0] + "." + want[1] + want[2], found);
                }
                var client = java.lang.classfile.ClassFile.of().parse(jar.getInputStream(jar.getEntry("zombie/network/GameClient.class")).readAllBytes());
                check("the game has GameClient.client", client.fields().stream().anyMatch(f -> f.fieldName().equalsString("client") && f.fieldType().equalsString("Z")));
                System.out.println("real names found");
            }
        }
        System.out.println("Keep zombie tests passed");
    }
}
