package net.wynasik.ibeeditor.client;

import com.mojang.blaze3d.platform.InputConstants;
import net.minecraft.client.KeyMapping;
import net.minecraft.client.Minecraft;
import net.minecraft.network.chat.Component;
import net.neoforged.api.distmarker.Dist;
import net.neoforged.bus.api.SubscribeEvent;
import net.neoforged.fml.common.EventBusSubscriber;
import net.neoforged.neoforge.client.event.ClientTickEvent;
import net.neoforged.neoforge.client.event.RegisterKeyMappingsEvent;
import net.wynasik.ibeeditor.IBEditor;
import net.wynasik.ibeeditor.client.screen.ItemEditorScreen;
import org.lwjgl.glfw.GLFW;

public final class ClientKeyHandler {
    private static final String CATEGORY = "key.categories.ibeeditor";

    public static final KeyMapping OPEN_EDITOR = new KeyMapping(
            "key.ibeeditor.open_editor",
            InputConstants.Type.KEYSYM,
            GLFW.GLFW_KEY_R,
            CATEGORY
    );

    private ClientKeyHandler() {
    }

    @EventBusSubscriber(modid = IBEditor.MOD_ID, bus = EventBusSubscriber.Bus.MOD, value = Dist.CLIENT)
    public static final class ModBusEvents {
        private ModBusEvents() {
        }

        @SubscribeEvent
        public static void registerKeyMappings(RegisterKeyMappingsEvent event) {
            event.register(OPEN_EDITOR);
        }
    }

    @EventBusSubscriber(modid = IBEditor.MOD_ID, value = Dist.CLIENT)
    public static final class GameBusEvents {
        private GameBusEvents() {
        }

        @SubscribeEvent
        public static void onClientTick(ClientTickEvent.Post event) {
            Minecraft minecraft = Minecraft.getInstance();

            while (OPEN_EDITOR.consumeClick()) {
                openEditor(minecraft);
            }
        }

        private static void openEditor(Minecraft minecraft) {
            if (minecraft == null || minecraft.player == null) {
                return;
            }

            // Не открываем редактор, если уже открыт чат/инвентарь/другой экран.
            // Так клавиша R не мешает печатать текст.
            if (minecraft.screen != null) {
                return;
            }

            if (minecraft.player.getMainHandItem().isEmpty()) {
                minecraft.player.displayClientMessage(Component.literal("Возьми предмет в главную руку."), false);
                return;
            }

            minecraft.setScreen(new ItemEditorScreen(minecraft.player.getMainHandItem().copy()));
        }
    }
}
