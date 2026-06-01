package net.wynasik.ibeeditor.client.command;

import net.minecraft.client.Minecraft;
import net.minecraft.commands.Commands;
import net.minecraft.network.chat.Component;
import net.neoforged.api.distmarker.Dist;
import net.neoforged.bus.api.SubscribeEvent;
import net.neoforged.fml.common.EventBusSubscriber;
import net.neoforged.neoforge.client.event.RegisterClientCommandsEvent;
import net.wynasik.ibeeditor.IBEditor;
import net.wynasik.ibeeditor.client.screen.ItemEditorScreen;

@EventBusSubscriber(modid = IBEditor.MOD_ID, value = Dist.CLIENT)
public final class ClientEditItemCommand {
    private ClientEditItemCommand() {
    }

    @SubscribeEvent
    public static void register(RegisterClientCommandsEvent event) {
        event.getDispatcher().register(
                Commands.literal("ibeedit")
                        .executes(ctx -> {
                            Minecraft minecraft = Minecraft.getInstance();

                            if (minecraft.player == null) {
                                return 0;
                            }

                            if (minecraft.player.getMainHandItem().isEmpty()) {
                                minecraft.player.displayClientMessage(Component.literal("Возьми предмет в главную руку."), false);
                                return 0;
                            }

                            minecraft.execute(() -> minecraft.setScreen(
                                    new ItemEditorScreen(minecraft.player.getMainHandItem().copy())
                            ));

                            return 1;
                        })
        );
    }
}
