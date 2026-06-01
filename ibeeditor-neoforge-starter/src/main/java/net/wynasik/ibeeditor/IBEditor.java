package net.wynasik.ibeeditor;

import net.neoforged.bus.api.IEventBus;
import net.neoforged.fml.common.Mod;

@Mod(IBEditor.MOD_ID)
public class IBEditor {
    public static final String MOD_ID = "ibeeditor";

    public IBEditor(IEventBus modEventBus) {
        // Команды регистрируются через @EventBusSubscriber.
    }
}
