package net.wynasik.ibeeditor.command;

import com.mojang.brigadier.arguments.BoolArgumentType;
import com.mojang.brigadier.arguments.IntegerArgumentType;
import com.mojang.brigadier.arguments.StringArgumentType;
import com.mojang.brigadier.exceptions.CommandSyntaxException;
import com.mojang.brigadier.exceptions.SimpleCommandExceptionType;
import net.minecraft.ChatFormatting;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.commands.Commands;
import net.minecraft.commands.arguments.ResourceLocationArgument;
import net.minecraft.core.component.DataComponents;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.network.chat.Component;
import net.minecraft.network.chat.MutableComponent;
import net.minecraft.network.chat.Style;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.item.component.ItemLore;
import net.minecraft.world.item.component.Unbreakable;
import net.neoforged.bus.api.SubscribeEvent;
import net.neoforged.fml.common.EventBusSubscriber;
import net.neoforged.neoforge.event.RegisterCommandsEvent;
import net.wynasik.ibeeditor.IBEditor;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.Base64;
import java.util.List;

@EventBusSubscriber(modid = IBEditor.MOD_ID)
public final class EditItemCommand {
    private static final SimpleCommandExceptionType NO_ITEM =
            new SimpleCommandExceptionType(Component.literal("Возьми предмет в главную руку."));

    private EditItemCommand() {
    }

    @SubscribeEvent
    public static void register(RegisterCommandsEvent event) {
        event.getDispatcher().register(
                Commands.literal("ibe")
                        // Для теста без OP/читов. Если нужно — верни .requires(source -> source.hasPermission(2)).

                        .then(Commands.literal("basic")
                                .then(Commands.argument("id", ResourceLocationArgument.id())
                                        .then(Commands.argument("count", IntegerArgumentType.integer(1, 99))
                                                .then(Commands.argument("damage", IntegerArgumentType.integer(0))
                                                        .then(Commands.argument("unbreakable", BoolArgumentType.bool())
                                                                .executes(ctx -> setBasic(
                                                                        ctx.getSource(),
                                                                        ResourceLocationArgument.getId(ctx, "id"),
                                                                        IntegerArgumentType.getInteger(ctx, "count"),
                                                                        IntegerArgumentType.getInteger(ctx, "damage"),
                                                                        BoolArgumentType.getBool(ctx, "unbreakable")
                                                                )))))))

                        .then(Commands.literal("name")
                                .then(Commands.literal("clear")
                                        .executes(ctx -> setName(ctx.getSource(), "")))
                                .then(Commands.argument("name", StringArgumentType.greedyString())
                                        .executes(ctx -> setName(ctx.getSource(), StringArgumentType.getString(ctx, "name")))))

                        // Ручной legacy-вариант. В чат лучше не вводить: символ § ванильный клиент может запретить.
                        .then(Commands.literal("namelegacy")
                                .then(Commands.literal("clear")
                                        .executes(ctx -> setName(ctx.getSource(), "")))
                                .then(Commands.argument("name", StringArgumentType.greedyString())
                                        .executes(ctx -> setLegacyName(ctx.getSource(), StringArgumentType.getString(ctx, "name")))))

                        // Безопасный вариант для GUI: legacy-строка закодирована в Base64 URL-safe.
                        // Так клиент не ругается на "недопустимые символы в чате" из-за §.
                        .then(Commands.literal("nameb64")
                                .then(Commands.literal("clear")
                                        .executes(ctx -> setName(ctx.getSource(), "")))
                                .then(Commands.argument("payload", StringArgumentType.greedyString())
                                        .executes(ctx -> setBase64LegacyName(ctx.getSource(), StringArgumentType.getString(ctx, "payload")))))

                        .then(Commands.literal("lore")
                                .then(Commands.literal("clear")
                                        .executes(ctx -> setLore(ctx.getSource(), "")))
                                .then(Commands.argument("text", StringArgumentType.greedyString())
                                        .executes(ctx -> setLore(ctx.getSource(), StringArgumentType.getString(ctx, "text")))))

                        // Безопасное форматированное lore из GUI: Base64 URL-safe, строки разделены буквальным \n.
                        .then(Commands.literal("loreb64")
                                .then(Commands.literal("clear")
                                        .executes(ctx -> setLore(ctx.getSource(), "")))
                                .then(Commands.argument("payload", StringArgumentType.greedyString())
                                        .executes(ctx -> setBase64LegacyLore(ctx.getSource(), StringArgumentType.getString(ctx, "payload")))))

                        .then(Commands.literal("clear")
                                .executes(ctx -> clear(ctx.getSource())))
        );
    }

    private static int setBasic(CommandSourceStack source, ResourceLocation itemId, int count, int damage, boolean unbreakable)
            throws CommandSyntaxException {
        ServerPlayer player = source.getPlayerOrException();

        Item item = BuiltInRegistries.ITEM.getOptional(itemId).orElse(null);
        if (item == null || item == Items.AIR) {
            source.sendFailure(Component.literal("IBE: предмет не найден: " + itemId));
            return 0;
        }

        ItemStack oldStack = editableStack(player);
        ItemStack newStack = new ItemStack(item, 1);

        // Сохраняем пользовательские данные со старого предмета, но ниже обязательно
        // переопределяем count/damage/max_stack_size под новый выбранный предмет.
        newStack.applyComponents(oldStack.getComponentsPatch());

        boolean damageable = new ItemStack(item).isDamageableItem();

        if (damageable) {
            // Ванильные предметы с прочностью не стакаются. Если сделать count > 1,
            // Minecraft часто игнорирует/ломает прочность. Поэтому для мечей/инструментов = 1.
            count = 1;
            newStack.remove(DataComponents.MAX_STACK_SIZE);

            int maxDamage = Math.max(0, new ItemStack(item).getMaxDamage() - 1);
            newStack.set(DataComponents.DAMAGE, Math.min(Math.max(0, damage), maxDamage));
        } else {
            // Для обычных предметов разрешаем до 99, даже если ванильный лимит 64.
            newStack.remove(DataComponents.DAMAGE);
            count = Math.max(1, Math.min(count, 99));

            if (count > new ItemStack(item).getMaxStackSize()) {
                newStack.set(DataComponents.MAX_STACK_SIZE, count);
            } else {
                newStack.remove(DataComponents.MAX_STACK_SIZE);
            }
        }

        newStack.setCount(count);

        if (unbreakable) {
            newStack.set(DataComponents.UNBREAKABLE, new Unbreakable(true));
        } else {
            newStack.remove(DataComponents.UNBREAKABLE);
        }

        player.setItemInHand(InteractionHand.MAIN_HAND, newStack);
        sync(player);

        source.sendSuccess(() -> Component.literal("IBE: основные свойства предмета обновлены."), false);
        return 1;
    }

    private static int setName(CommandSourceStack source, String name) throws CommandSyntaxException {
        ServerPlayer player = source.getPlayerOrException();
        ItemStack stack = editableStack(player);

        if (name.isBlank()) {
            stack.remove(DataComponents.CUSTOM_NAME);
        } else {
            stack.set(DataComponents.CUSTOM_NAME, Component.literal(name));
        }

        sync(player);
        source.sendSuccess(() -> Component.literal("IBE: имя предмета обновлено."), false);
        return 1;
    }

    private static int setLegacyName(CommandSourceStack source, String name) throws CommandSyntaxException {
        ServerPlayer player = source.getPlayerOrException();
        ItemStack stack = editableStack(player);

        if (name.isBlank()) {
            stack.remove(DataComponents.CUSTOM_NAME);
        } else {
            stack.set(DataComponents.CUSTOM_NAME, parseLegacyComponent(name));
        }

        sync(player);
        source.sendSuccess(() -> Component.literal("IBE: форматированное имя предмета обновлено."), false);
        return 1;
    }

    private static int setBase64LegacyName(CommandSourceStack source, String payload) throws CommandSyntaxException {
        String decoded;

        try {
            decoded = new String(Base64.getUrlDecoder().decode(payload), StandardCharsets.UTF_8);
        } catch (IllegalArgumentException exception) {
            source.sendFailure(Component.literal("IBE: неправильные данные имени."));
            return 0;
        }

        return setLegacyName(source, decoded);
    }

    private static MutableComponent parseLegacyComponent(String text) {
        MutableComponent root = Component.empty();
        StringBuilder current = new StringBuilder();
        Style style = Style.EMPTY;

        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);

            if (c == '§' && i + 1 < text.length()) {
                appendLegacyPart(root, current, style);
                char code = Character.toLowerCase(text.charAt(++i));

                if (code == 'r') {
                    style = Style.EMPTY;
                    continue;
                }

                // Наш безопасный RGB-маркер из GUI: §xRRGGBB. Он едет в команде через Base64,
                // поэтому клиент не ругается на недопустимые символы.
                if (code == 'x' && i + 6 < text.length()) {
                    String hex = text.substring(i + 1, i + 7);
                    try {
                        style = style.withColor(Integer.parseInt(hex, 16) & 0xFFFFFF);
                        i += 6;
                    } catch (NumberFormatException ignored) {
                        // Если hex сломан — просто игнорируем маркер.
                    }
                    continue;
                }

                ChatFormatting formatting = ChatFormatting.getByCode(code);
                if (formatting != null) {
                    if (formatting.isColor()) {
                        // Цвет в Minecraft сбрасывает старый цвет, но оставляем стили как в IBE-подобном редакторе.
                        style = style.withColor(formatting);
                    } else {
                        style = switch (formatting) {
                            case BOLD -> style.withBold(true);
                            case ITALIC -> style.withItalic(true);
                            case UNDERLINE -> style.withUnderlined(true);
                            case STRIKETHROUGH -> style.withStrikethrough(true);
                            case OBFUSCATED -> style.withObfuscated(true);
                            default -> style.applyLegacyFormat(formatting);
                        };
                    }
                }
            } else {
                current.append(c);
            }
        }

        appendLegacyPart(root, current, style);
        return root;
    }

    private static void appendLegacyPart(MutableComponent root, StringBuilder current, Style style) {
        if (current.isEmpty()) {
            return;
        }

        MutableComponent part = Component.literal(current.toString());
        part.setStyle(style);
        root.append(part);
        current.setLength(0);
    }

    private static int setBase64LegacyLore(CommandSourceStack source, String payload) throws CommandSyntaxException {
        String decoded;

        try {
            decoded = new String(Base64.getUrlDecoder().decode(payload), StandardCharsets.UTF_8);
        } catch (IllegalArgumentException exception) {
            source.sendFailure(Component.literal("IBE: неправильные данные описания."));
            return 0;
        }

        ServerPlayer player = source.getPlayerOrException();
        ItemStack stack = editableStack(player);

        if (decoded.isBlank()) {
            stack.remove(DataComponents.LORE);
        } else {
            List<Component> lines = Arrays.stream(decoded.split("\\\\n", -1))
                    .filter(line -> !line.isBlank())
                    .map(EditItemCommand::parseLegacyComponent)
                    .map(component -> (Component) component)
                    .toList();
            stack.set(DataComponents.LORE, new ItemLore(lines));
        }

        sync(player);
        source.sendSuccess(() -> Component.literal("IBE: форматированное описание предмета обновлено."), false);
        return 1;
    }

    private static int setLore(CommandSourceStack source, String text) throws CommandSyntaxException {
        ServerPlayer player = source.getPlayerOrException();
        ItemStack stack = editableStack(player);

        if (text.isBlank()) {
            stack.remove(DataComponents.LORE);
        } else {
            List<Component> lines = Arrays.stream(text.split("\\\\n", -1))
                    .map(Component::literal)
                    .map(component -> (Component) component)
                    .toList();
            stack.set(DataComponents.LORE, new ItemLore(lines));
        }

        sync(player);
        source.sendSuccess(() -> Component.literal("IBE: lore предмета обновлён."), false);
        return 1;
    }

    private static int clear(CommandSourceStack source) throws CommandSyntaxException {
        ServerPlayer player = source.getPlayerOrException();
        ItemStack stack = editableStack(player);

        stack.remove(DataComponents.CUSTOM_NAME);
        stack.remove(DataComponents.LORE);
        stack.remove(DataComponents.UNBREAKABLE);

        sync(player);
        source.sendSuccess(() -> Component.literal("IBE: данные предмета очищены."), false);
        return 1;
    }

    private static ItemStack editableStack(ServerPlayer player) throws CommandSyntaxException {
        ItemStack stack = player.getMainHandItem();
        if (stack.isEmpty()) {
            throw NO_ITEM.create();
        }
        return stack;
    }

    private static void sync(ServerPlayer player) {
        player.getInventory().setChanged();
        player.containerMenu.broadcastChanges();
    }
}
