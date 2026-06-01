package net.wynasik.ibeeditor.client.screen;

import net.minecraft.ChatFormatting;
import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.EditBox;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.client.renderer.RenderType;
import net.minecraft.core.component.DataComponents;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.network.chat.Component;
import net.minecraft.network.chat.MutableComponent;
import net.minecraft.network.chat.Style;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.util.FormattedCharSequence;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.item.component.ItemLore;
import net.wynasik.ibeeditor.IBEditor;
import net.wynasik.ibeeditor.client.ClientVisualFix;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Iterator;
import java.util.List;
import java.util.Optional;

public class ItemEditorScreen extends Screen {
    private final ItemStack previewStack;

    private Tab activeTab = Tab.BASIC;

    private EditBox itemIdBox;
    private EditBox countBox;
    private EditBox damageBox;
    private EditBox displayNameBox;
    private final List<EditBox> loreBoxes = new ArrayList<>();

    private boolean unbreakable;

    private String savedItemId;
    private String savedCount;
    private String savedDamage;
    private String savedDisplayName;
    private final List<String> savedLoreLines = new ArrayList<>();

    private final List<TextFormatRange> displayFormats = new ArrayList<>();
    private final List<List<TextFormatRange>> loreFormats = new ArrayList<>();

    // -1 = название, 0..n = строка описания.
    private int activeTextTarget = -1;
    private boolean textDragSelecting = false;
    private int textDragAnchor = 0;
    private int customTextColor = 0xFF55FF;

    private static final int WHITE = 0xFFFFFFFF;
    private static final int TEXT = 0xFFE8EAED;
    private static final int MUTED = 0xFF8F96A3;
    private static final int YELLOW = 0xFFFFF06A;
    private static final int ACCENT = 0xFF5CC8FF;
    private static final int ACCENT_DARK = 0xFF123044;
    private static final int BG = 0xFF070A0F;
    private static final int FRAME = 0xFF10151D;
    private static final int CARD = 0xFF171E2A;
    private static final int CARD_HOVER = 0xFF202A38;
    private static final int PANEL = 0xFF0B1017;
    private static final int PANEL_2 = 0xFF111824;
    private static final int BORDER = 0xFF2C3542;
    private static final int BORDER_LIGHT = 0xFF536171;
    private static final int GREEN = 0xFF24C840;
    private static final int RED = 0xFFE53935;

    private static final ResourceLocation ICON_SEARCH = gui("search");
    private static final ResourceLocation ICON_SETTINGS = gui("settings");
    private static final ResourceLocation ICON_SAVE = gui("save");
    private static final ResourceLocation ICON_RESET = gui("reset");
    private static final ResourceLocation ICON_EDITOR = gui("editor");
    private static final ResourceLocation ICON_TEXT_CONVERT = gui("text_convert");
    private static final ResourceLocation ICON_MOVE_UP = gui("move_up");
    private static final ResourceLocation ICON_MOVE_DOWN = gui("move_down");
    private static final ResourceLocation ICON_REMOVE = gui("remove");

    private static final ResourceLocation ICON_TEXT_BOLD = gui("text_bold");
    private static final ResourceLocation ICON_TEXT_ITALIC = gui("text_italic");
    private static final ResourceLocation ICON_TEXT_UNDERLINE = gui("text_underline");
    private static final ResourceLocation ICON_TEXT_STRIKETHROUGH = gui("text_strikethrough");
    private static final ResourceLocation ICON_TEXT_OBFUSCATED = gui("text_obfuscated");

    private static final ResourceLocation COLOR_BLACK = gui("color_black");
    private static final ResourceLocation COLOR_DARK_BLUE = gui("color_dark_blue");
    private static final ResourceLocation COLOR_DARK_GREEN = gui("color_dark_green");
    private static final ResourceLocation COLOR_DARK_AQUA = gui("color_dark_aqua");
    private static final ResourceLocation COLOR_DARK_RED = gui("color_dark_red");
    private static final ResourceLocation COLOR_DARK_PURPLE = gui("color_dark_purple");
    private static final ResourceLocation COLOR_GOLD = gui("color_gold");
    private static final ResourceLocation COLOR_GRAY = gui("color_gray");
    private static final ResourceLocation COLOR_DARK_GRAY = gui("color_dark_gray");
    private static final ResourceLocation COLOR_BLUE = gui("color_blue");
    private static final ResourceLocation COLOR_GREEN = gui("color_green");
    private static final ResourceLocation COLOR_AQUA = gui("color_aqua");
    private static final ResourceLocation COLOR_RED = gui("color_red");
    private static final ResourceLocation COLOR_LIGHT_PURPLE = gui("color_light_purple");
    private static final ResourceLocation COLOR_YELLOW = gui("color_yellow");
    private static final ResourceLocation COLOR_WHITE = gui("color_white");
    private static final ResourceLocation COLOR_CUSTOM = gui("color_custom");

    private static ResourceLocation gui(String name) {
        return ResourceLocation.fromNamespaceAndPath(IBEditor.MOD_ID, "textures/gui/" + name + ".png");
    }

    public ItemEditorScreen(ItemStack previewStack) {
        super(Component.literal("IBE Editor"));
        ClientVisualFix.apply();

        this.previewStack = previewStack;
        this.unbreakable = previewStack.has(DataComponents.UNBREAKABLE);
        this.savedItemId = BuiltInRegistries.ITEM.getKey(previewStack.getItem()).toString();
        this.savedCount = String.valueOf(previewStack.getCount());
        this.savedDamage = previewStack.isDamageableItem() ? String.valueOf(previewStack.getDamageValue()) : "Нет";

        Component customName = previewStack.get(DataComponents.CUSTOM_NAME);
        if (customName == null) {
            this.savedDisplayName = "";
        } else {
            this.savedDisplayName = parseFormattedComponent(customName, this.displayFormats);
        }

        ItemLore lore = previewStack.getOrDefault(DataComponents.LORE, ItemLore.EMPTY);
        for (Component line : lore.lines()) {
            List<TextFormatRange> formats = new ArrayList<>();
            this.savedLoreLines.add(parseFormattedComponent(line, formats));
            this.loreFormats.add(formats);
        }
    }

    private String parseFormattedComponent(Component component, List<TextFormatRange> targetFormats) {
        StringBuilder plainText = new StringBuilder();
        int[] index = new int[]{0};

        component.visit((style, text) -> {
            int start = index[0];
            int end = start + text.length();
            plainText.append(text);

            if (end > start) {
                if (style.getColor() != null) {
                    int rgb = style.getColor().getValue() & 0xFFFFFF;
                    ChatFormatting named = findNamedColor(rgb);
                    if (named != null) {
                        targetFormats.add(new TextFormatRange(start, end, FormatType.COLOR, named));
                    } else {
                        targetFormats.add(new TextFormatRange(start, end, FormatType.COLOR, null, rgb));
                        customTextColor = rgb;
                    }
                }
                if (style.isBold()) targetFormats.add(new TextFormatRange(start, end, FormatType.BOLD, null));
                if (style.isItalic()) targetFormats.add(new TextFormatRange(start, end, FormatType.ITALIC, null));
                if (style.isUnderlined()) targetFormats.add(new TextFormatRange(start, end, FormatType.UNDERLINE, null));
                if (style.isStrikethrough()) targetFormats.add(new TextFormatRange(start, end, FormatType.STRIKETHROUGH, null));
                if (style.isObfuscated()) targetFormats.add(new TextFormatRange(start, end, FormatType.OBFUSCATED, null));
            }

            index[0] = end;
            return Optional.empty();
        }, Style.EMPTY);

        return plainText.toString();
    }

    private ChatFormatting findNamedColor(int rgb) {
        for (ChatFormatting formatting : ChatFormatting.values()) {
            if (formatting.isColor() && formatting.getColor() != null && (formatting.getColor() & 0xFFFFFF) == rgb) {
                return formatting;
            }
        }
        return null;
    }

    @Override
    protected void init() {
        ClientVisualFix.apply();
        loreBoxes.clear();
        ensureLoreFormatsSize();

        if (activeTab == Tab.BASIC) {
            initBasicTab();
        } else if (activeTab == Tab.DISPLAY) {
            initDisplayTab();
        } else if (activeTab == Tab.SETTINGS) {
            initSettingsTab();
        }
    }

    private void initBasicTab() {
        int x = contentX();
        int y = contentY() + 18;
        int fieldX = x + 150;
        int fieldW = Math.max(260, contentRight() - fieldX - 58);

        this.itemIdBox = new EditBox(this.font, fieldX, y, fieldW, 20, Component.literal("ID предмета"));
        this.itemIdBox.setMaxLength(128);
        this.itemIdBox.setValue(savedItemId);
        this.addRenderableWidget(this.itemIdBox);

        this.countBox = new EditBox(this.font, fieldX, y + 42, fieldW, 20, Component.literal("Количество"));
        this.countBox.setMaxLength(3);
        this.countBox.setValue(savedCount);
        this.addRenderableWidget(this.countBox);

        this.damageBox = new EditBox(this.font, fieldX, y + 84, fieldW, 20, Component.literal("Прочность"));
        this.damageBox.setMaxLength(6);
        if (unbreakable) {
            this.damageBox.setValue("");
            this.damageBox.active = false;
            this.damageBox.setEditable(false);
        } else if (isCurrentInputDamageable()) {
            this.damageBox.setValue("Нет".equals(savedDamage) || "Недоступно".equals(savedDamage) ? "0" : savedDamage);
            this.damageBox.active = true;
            this.damageBox.setEditable(true);
        } else {
            this.damageBox.setValue("Нет");
            this.damageBox.active = false;
            this.damageBox.setEditable(false);
        }
        this.addRenderableWidget(this.damageBox);

        int bx = fieldX + fieldW + 8;
        this.addRenderableWidget(Button.builder(Component.empty(), button -> openItemSelector()).bounds(bx, y, 26, 20).build());
        this.addRenderableWidget(Button.builder(Component.empty(), button -> {
            savedCount = String.valueOf(previewStack.getCount());
            countBox.setValue(savedCount);
        }).bounds(bx, y + 42, 26, 20).build());
        this.addRenderableWidget(Button.builder(Component.empty(), button -> resetDamageField()).bounds(bx, y + 84, 26, 20).build());

        this.addRenderableWidget(Button.builder(Component.literal(unbreakable ? "✓" : ""), button -> {
            unbreakable = !unbreakable;
            button.setMessage(Component.literal(unbreakable ? "✓" : ""));
            updateDamageBoxState();
        }).bounds(fieldX, y + 126, 22, 22).build());

        addBottomButtons();
        this.setInitialFocus(this.itemIdBox);
    }

    private void initDisplayTab() {
        int x = contentX();
        int y = contentY() + 18;
        int fieldX = x + 150;
        int fieldW = Math.max(300, contentRight() - fieldX - 122);

        this.displayNameBox = new EditBox(this.font, fieldX, y, fieldW, 20, Component.literal("Название"));
        this.displayNameBox.setMaxLength(256);
        this.displayNameBox.setValue(savedDisplayName);
        this.displayNameBox.setHint(Component.literal("Название предмета"));
        this.displayNameBox.setCanLoseFocus(false);
        this.displayNameBox.setResponder(value -> savedDisplayName = value);
        this.displayNameBox.setFormatter(this::formatDisplayNameText);
        this.addRenderableWidget(this.displayNameBox);

        int bx = fieldX + fieldW + 8;
        this.addRenderableWidget(Button.builder(Component.empty(), button -> {
            savedDisplayName = "";
            displayNameBox.setValue("");
            displayFormats.clear();
        }).bounds(bx, y, 26, 20).build());

        int loreStartY = y + 42;
        for (int i = 0; i < savedLoreLines.size(); i++) {
            addLoreEditor(i, fieldX, fieldW, loreStartY + i * 38);
        }

        int addY = loreStartY + savedLoreLines.size() * 38 + 8;
        this.addRenderableWidget(Button.builder(Component.literal("+"), button -> addLoreLine())
                .bounds(fieldX + Math.max(0, Math.min(120, fieldW / 2 - 12)), addY, 24, 24)
                .build());

        addBottomButtons();
        this.setInitialFocus(this.displayNameBox);
        this.activeTextTarget = -1;
    }

    private void initSettingsTab() {
        int x = contentX();
        int y = contentY() + 24;
        int w = 250;

        this.addRenderableWidget(Button.builder(Component.literal("Применить визуальные настройки"), button -> {
            ClientVisualFix.apply();
            showMessage("Настройки интерфейса применены.");
        }).bounds(x + 25, y + 36, w, 22).build());

        this.addRenderableWidget(Button.builder(Component.literal("Сбросить поля вкладки"), button -> {
            resetCurrentTabData();
            showMessage("Данные текущей вкладки сброшены.");
        }).bounds(x + 25, y + 72, w, 22).build());

        this.addRenderableWidget(Button.builder(Component.literal("Закрыть"), button -> onClose())
                .bounds(x + 25, y + 108, w, 22).build());
    }

    private void addLoreEditor(int index, int fieldX, int fieldW, int y) {
        EditBox box = new EditBox(this.font, fieldX, y, fieldW, 20, Component.literal("Описание №" + (index + 1)));
        box.setMaxLength(256);
        box.setValue(savedLoreLines.get(index));
        box.setCanLoseFocus(false);
        box.setFormatter((visibleText, firstCharacterIndex) -> formatText(visibleText, firstCharacterIndex, loreFormats.get(index)));
        box.setResponder(value -> {
            if (index >= 0 && index < savedLoreLines.size()) savedLoreLines.set(index, value);
        });
        loreBoxes.add(box);
        this.addRenderableWidget(box);

        int bx = fieldX + fieldW + 8;
        this.addRenderableWidget(Button.builder(Component.empty(), button -> moveLoreLine(index, -1)).bounds(bx, y, 22, 20).build());
        this.addRenderableWidget(Button.builder(Component.empty(), button -> moveLoreLine(index, 1)).bounds(bx + 26, y, 22, 20).build());
        this.addRenderableWidget(Button.builder(Component.empty(), button -> removeLoreLine(index)).bounds(bx + 52, y, 22, 20).build());
        this.addRenderableWidget(Button.builder(Component.empty(), button -> resetLoreLine(index)).bounds(bx + 78, y, 22, 20).build());
    }

    private void addBottomButtons() {
        if (activeTab == Tab.SETTINGS) return;
        int y = uiY() + uiH() - 38;
        int btnW = 160;
        this.addRenderableWidget(Button.builder(Component.literal("Отмена"), button -> onClose())
                .bounds(uiX() + uiW() / 2 - btnW - 14, y, btnW, 22).build());
        this.addRenderableWidget(Button.builder(Component.literal("Готово"), button -> save())
                .bounds(uiX() + uiW() / 2 + 14, y, btnW, 22).build());
    }

    private void addLoreLine() {
        rememberFields();
        savedLoreLines.add("");
        loreFormats.add(new ArrayList<>());
        rebuildWidgets();
    }

    private void removeLoreLine(int index) {
        rememberFields();
        if (index >= 0 && index < savedLoreLines.size()) {
            savedLoreLines.remove(index);
            if (index < loreFormats.size()) loreFormats.remove(index);
        }
        rebuildWidgets();
    }

    private void moveLoreLine(int index, int direction) {
        rememberFields();
        int target = index + direction;
        if (index < 0 || index >= savedLoreLines.size() || target < 0 || target >= savedLoreLines.size()) return;
        String value = savedLoreLines.remove(index);
        savedLoreLines.add(target, value);
        if (index < loreFormats.size()) {
            List<TextFormatRange> formats = loreFormats.remove(index);
            loreFormats.add(target, formats);
        }
        rebuildWidgets();
    }

    private void resetLoreLine(int index) {
        rememberFields();
        ItemLore lore = previewStack.getOrDefault(DataComponents.LORE, ItemLore.EMPTY);
        if (index >= 0 && index < savedLoreLines.size()) {
            if (index < lore.lines().size()) {
                List<TextFormatRange> formats = new ArrayList<>();
                savedLoreLines.set(index, parseFormattedComponent(lore.lines().get(index), formats));
                ensureLoreFormatsSize();
                loreFormats.set(index, formats);
            } else {
                savedLoreLines.set(index, "");
                ensureLoreFormatsSize();
                loreFormats.get(index).clear();
            }
        }
        rebuildWidgets();
    }

    private void resetCurrentTabData() {
        if (activeTab == Tab.BASIC) {
            savedItemId = BuiltInRegistries.ITEM.getKey(previewStack.getItem()).toString();
            savedCount = String.valueOf(previewStack.getCount());
            savedDamage = previewStack.isDamageableItem() ? String.valueOf(previewStack.getDamageValue()) : "Нет";
            unbreakable = previewStack.has(DataComponents.UNBREAKABLE);
        } else if (activeTab == Tab.DISPLAY) {
            Component customName = previewStack.get(DataComponents.CUSTOM_NAME);
            displayFormats.clear();
            savedDisplayName = customName == null ? "" : parseFormattedComponent(customName, displayFormats);
            savedLoreLines.clear();
            loreFormats.clear();
            ItemLore lore = previewStack.getOrDefault(DataComponents.LORE, ItemLore.EMPTY);
            for (Component line : lore.lines()) {
                List<TextFormatRange> formats = new ArrayList<>();
                savedLoreLines.add(parseFormattedComponent(line, formats));
                loreFormats.add(formats);
            }
        }
        rebuildWidgets();
    }

    private void openItemSelector() {
        rememberFields();
        Minecraft.getInstance().setScreen(new ItemSelectionScreen(this, savedItemId, selectedId -> {
            savedItemId = selectedId;
            if (itemIdBox != null) itemIdBox.setValue(selectedId);
            if (isItemDamageable(selectedId)) {
                if ("Нет".equals(savedDamage)) savedDamage = "0";
                if (damageBox != null) damageBox.setValue(savedDamage);
            } else {
                savedDamage = "Нет";
                if (damageBox != null) damageBox.setValue("Нет");
            }
            updateDamageBoxState();
        }));
    }

    @Override
    public void render(GuiGraphics g, int mouseX, int mouseY, float partialTick) {
        updateDamageBoxState();
        drawBackground(g);
        drawFrame(g);
        drawModuleGrid(g, mouseX, mouseY);

        if (activeTab == Tab.BASIC) drawBasicLabels(g);
        else if (activeTab == Tab.DISPLAY) drawDisplayLabels(g);
        else if (activeTab == Tab.SETTINGS) drawSettingsText(g);

        super.render(g, mouseX, mouseY, partialTick);

        if (activeTab == Tab.BASIC) drawBasicIcons(g);
        else if (activeTab == Tab.DISPLAY) {
            drawDisplayIcons(g);
            drawTextToolbar(g, mouseX, mouseY);
        }
    }

    private void drawBackground(GuiGraphics g) {
        g.fill(0, 0, this.width, this.height, BG);
        for (int x = 0; x < this.width; x += 24) {
            for (int y = 0; y < this.height; y += 24) {
                g.fill(x, y, x + 24, y + 24, ((x + y) / 24) % 2 == 0 ? 0x120B2233 : 0x10000000);
            }
        }
    }

    private void drawFrame(GuiGraphics g) {
        int x = uiX();
        int y = uiY();
        int w = uiW();
        int h = uiH();
        g.fill(x, y, x + w, y + h, FRAME);
        g.fill(x + 2, y + 2, x + w - 2, y + h - 2, PANEL);
        g.fill(x, y, x + w, y + 2, BORDER_LIGHT);
        g.fill(x, y + h - 2, x + w, y + h, 0xFF05070A);
        g.fill(x, y, x + 2, y + h, BORDER_LIGHT);
        g.fill(x + w - 2, y, x + w, y + h, 0xFF05070A);

        g.fill(x, y, x + w, y + headerH(), 0xFF0D121A);
        g.fill(x, y + headerH() - 2, x + w, y + headerH(), BORDER);
        g.drawCenteredString(this.font, Component.literal("IBE Editor"), this.width / 2, y + 8, WHITE);

        g.fill(x + 14, contentY() - 12, x + w - 14, y + h - 46, PANEL_2);
        g.fill(x + 14, contentY() - 12, x + w - 14, contentY() - 10, BORDER);
        g.fill(x + 14, y + h - 48, x + w - 14, y + h - 46, BORDER);
    }

    private void drawModuleGrid(GuiGraphics g, int mouseX, int mouseY) {
        int gap = 6;
        int tileW = (uiW() - 40 - gap * 2) / 3;
        int tileH = 56;
        int x = uiX() + 20;
        int y = uiY() + 32;
        drawModuleTile(g, x, y, tileW, tileH, Tab.BASIC, ICON_EDITOR, "Основное", "ID, количество, прочность", mouseX, mouseY);
        drawModuleTile(g, x + tileW + gap, y, tileW, tileH, Tab.DISPLAY, ICON_TEXT_CONVERT, "Отображение", "Название и описание", mouseX, mouseY);
        drawModuleTile(g, x + (tileW + gap) * 2, y, tileW, tileH, Tab.SETTINGS, ICON_SETTINGS, "Настройки", "Визуал и сброс", mouseX, mouseY);
    }

    private void drawModuleTile(GuiGraphics g, int x, int y, int w, int h, Tab tab, ResourceLocation icon, String title, String subtitle, int mouseX, int mouseY) {
        boolean selected = activeTab == tab;
        boolean hovered = clicked(mouseX, mouseY, x, y, w, h);
        int bg = selected ? ACCENT_DARK : (hovered ? CARD_HOVER : CARD);
        g.fill(x, y, x + w, y + h, bg);
        g.fill(x, y, x + w, y + 1, selected ? ACCENT : BORDER_LIGHT);
        g.fill(x, y + h - 1, x + w, y + h, 0xFF05070A);
        g.fill(x, y, x + 1, y + h, selected ? ACCENT : BORDER);
        g.fill(x + w - 1, y, x + w, y + h, 0xFF05070A);
        drawIcon(g, icon, x + 12, y + 10);
        g.drawString(this.font, title, x + 36, y + 10, selected ? YELLOW : TEXT, false);
        g.drawString(this.font, subtitle, x + 36, y + 28, MUTED, false);
    }

    private void drawSettingsText(GuiGraphics g) {
        int x = contentX() + 25;
        int y = contentY() + 24;
        g.drawString(this.font, "Настройки", x, y, YELLOW, false);
        g.drawString(this.font, "Здесь можно применить визуальные настройки и сбросить текущую вкладку.", x, y + 18, MUTED, false);
    }

    private void drawBasicLabels(GuiGraphics g) {
        int x = contentX();
        int y = contentY() + 18;
        int labelX = x + 20;
        g.drawString(this.font, "ID предмета", labelX, y + 6, TEXT, false);
        g.drawString(this.font, "Количество", labelX + 14, y + 48, TEXT, false);
        boolean damageable = isCurrentInputDamageable();
        if (unbreakable) {
            g.drawString(this.font, "Недоступно", labelX + 10, y + 90, MUTED, false);
            g.drawString(this.font, "Пока включено: Неразрушимый", x + 150, y + 106, MUTED, false);
        } else {
            g.drawString(this.font, damageable ? "Повреждение" : "Прочность", labelX + 10, y + 90, damageable ? TEXT : MUTED, false);
            if (!damageable) g.drawString(this.font, "У этого предмета нет прочности", x + 150, y + 106, MUTED, false);
        }
        g.drawString(this.font, "Неразрушимый", labelX - 8, y + 132, TEXT, false);
    }

    private void drawDisplayLabels(GuiGraphics g) {
        int x = contentX();
        int y = contentY() + 18;
        int fieldX = x + 150;
        int labelX = x + 20;
        g.drawString(this.font, "Название", labelX, y + 6, TEXT, false);
        boolean selected = getSelectedActiveRange() != null;
        g.drawString(this.font, selected ? "Можно применить форматирование" : "Выдели текст мышкой или Shift+стрелки", fieldX, y + 26, selected ? 0xFF80FF80 : MUTED, false);

        int loreY = y + 42;
        for (int i = 0; i < savedLoreLines.size(); i++) {
            g.drawString(this.font, "Описание №" + (i + 1), labelX - 8, loreY + i * 38 + 6, TEXT, false);
        }
    }

    private void drawBasicIcons(GuiGraphics g) {
        int x = contentX();
        int y = contentY() + 18;
        int fieldX = x + 150;
        int fieldW = Math.max(260, contentRight() - fieldX - 58);
        int bx = fieldX + fieldW + 8;
        drawIcon(g, ICON_SEARCH, bx + 5, y + 2);
        drawIcon(g, ICON_RESET, bx + 5, y + 44);
        drawIcon(g, ICON_RESET, bx + 5, y + 86);
    }

    private void drawDisplayIcons(GuiGraphics g) {
        int x = contentX();
        int y = contentY() + 18;
        int fieldX = x + 150;
        int fieldW = Math.max(300, contentRight() - fieldX - 122);
        int bx = fieldX + fieldW + 8;
        drawIcon(g, ICON_RESET, bx + 5, y + 2);
        int loreY = y + 42;
        for (int i = 0; i < savedLoreLines.size(); i++) {
            int rowY = loreY + i * 38;
            drawIcon(g, ICON_MOVE_UP, bx + 3, rowY + 2);
            drawIcon(g, ICON_MOVE_DOWN, bx + 29, rowY + 2);
            drawIcon(g, ICON_REMOVE, bx + 55, rowY + 2);
            drawIcon(g, ICON_RESET, bx + 81, rowY + 2);
        }
    }

    private void drawTextToolbar(GuiGraphics g, int mouseX, int mouseY) {
        int x = toolbarX();
        int y = uiY() + headerH() - 30;
        boolean enabled = getSelectedActiveRange() != null;
        drawToolbarIcon(g, x, y, ICON_TEXT_BOLD, enabled, mouseX, mouseY);
        drawToolbarIcon(g, x + 32, y, ICON_TEXT_ITALIC, enabled, mouseX, mouseY);
        drawToolbarIcon(g, x + 64, y, ICON_TEXT_UNDERLINE, enabled, mouseX, mouseY);
        drawToolbarIcon(g, x + 96, y, ICON_TEXT_STRIKETHROUGH, enabled, mouseX, mouseY);
        drawToolbarIcon(g, x + 128, y, ICON_TEXT_OBFUSCATED, enabled, mouseX, mouseY);

        int colorX = x + 174;
        int colorY = y + 4;
        ResourceLocation[] colors = getColorTextures();
        for (int i = 0; i < colors.length; i++) drawColorIcon(g, colorX + i * 18, colorY, colors[i], enabled, mouseX, mouseY);
        drawColorIcon(g, colorX + colors.length * 18 + 18, colorY, COLOR_CUSTOM, enabled, mouseX, mouseY);
        if (!enabled) g.drawString(this.font, "выдели текст", x, y + 28, MUTED, false);
    }

    private void drawToolbarIcon(GuiGraphics g, int x, int y, ResourceLocation icon, boolean enabled, int mouseX, int mouseY) {
        int bg = enabled ? 0xFFB8B8B8 : 0xFF555555;
        if (enabled && isHovered(mouseX, mouseY, x, y, 25, 25)) bg = 0xFFFFFFFF;
        g.fill(x, y, x + 25, y + 25, bg);
        g.fill(x, y, x + 25, y + 1, 0xFFFFFFFF);
        g.fill(x, y, x + 1, y + 25, 0xFFFFFFFF);
        g.fill(x + 24, y, x + 25, y + 25, 0xFF000000);
        g.fill(x, y + 24, x + 25, y + 25, 0xFF000000);
        drawIcon(g, icon, x + 4, y + 4);
    }

    private void drawColorIcon(GuiGraphics g, int x, int y, ResourceLocation icon, boolean enabled, int mouseX, int mouseY) {
        int border = enabled && isHovered(mouseX, mouseY, x, y, 16, 16) ? 0xFFFFFFFF : 0xFF222222;
        g.fill(x - 1, y - 1, x + 17, y + 17, border);
        drawIcon(g, icon, x, y);
        if (!enabled) g.fill(x, y, x + 16, y + 16, 0x88555555);
    }

    private FormattedCharSequence formatDisplayNameText(String visibleText, int firstCharacterIndex) {
        return formatText(visibleText, firstCharacterIndex, displayFormats);
    }

    private FormattedCharSequence formatText(String visibleText, int firstCharacterIndex, List<TextFormatRange> formats) {
        if (visibleText.isEmpty()) return FormattedCharSequence.EMPTY;
        MutableComponent root = Component.empty();
        int segmentStart = 0;
        Style lastStyle = styleAt(firstCharacterIndex, formats);
        for (int i = 1; i <= visibleText.length(); i++) {
            Style style = i < visibleText.length() ? styleAt(firstCharacterIndex + i, formats) : null;
            if (i == visibleText.length() || !lastStyle.equals(style)) {
                MutableComponent component = Component.literal(visibleText.substring(segmentStart, i));
                component.setStyle(lastStyle);
                root.append(component);
                segmentStart = i;
                lastStyle = style;
            }
        }
        return root.getVisualOrderText();
    }

    private Style styleAt(int index, List<TextFormatRange> formats) {
        Style style = Style.EMPTY;
        for (TextFormatRange range : formats) {
            if (!range.contains(index)) continue;
            if (range.type == FormatType.COLOR) {
                if (range.customColor != null) style = style.withColor(range.customColor);
                else style = style.withColor(range.color);
            } else if (range.type == FormatType.BOLD) style = style.withBold(true);
            else if (range.type == FormatType.ITALIC) style = style.withItalic(true);
            else if (range.type == FormatType.UNDERLINE) style = style.withUnderlined(true);
            else if (range.type == FormatType.STRIKETHROUGH) style = style.withStrikethrough(true);
            else if (range.type == FormatType.OBFUSCATED) style = style.withObfuscated(true);
        }
        return style;
    }

    private ResourceLocation[] getColorTextures() {
        return new ResourceLocation[]{COLOR_BLACK, COLOR_DARK_BLUE, COLOR_DARK_GREEN, COLOR_DARK_AQUA, COLOR_DARK_RED, COLOR_DARK_PURPLE, COLOR_GOLD, COLOR_GRAY, COLOR_DARK_GRAY, COLOR_BLUE, COLOR_GREEN, COLOR_AQUA, COLOR_RED, COLOR_LIGHT_PURPLE, COLOR_YELLOW, COLOR_WHITE};
    }

    private ChatFormatting[] getColorCodes() {
        return new ChatFormatting[]{ChatFormatting.BLACK, ChatFormatting.DARK_BLUE, ChatFormatting.DARK_GREEN, ChatFormatting.DARK_AQUA, ChatFormatting.DARK_RED, ChatFormatting.DARK_PURPLE, ChatFormatting.GOLD, ChatFormatting.GRAY, ChatFormatting.DARK_GRAY, ChatFormatting.BLUE, ChatFormatting.GREEN, ChatFormatting.AQUA, ChatFormatting.RED, ChatFormatting.LIGHT_PURPLE, ChatFormatting.YELLOW, ChatFormatting.WHITE};
    }

    private void drawIcon(GuiGraphics g, ResourceLocation icon, int x, int y) {
        g.blit(RenderType::guiTextured, icon, x, y, 0, 0, 16, 16, 16, 16);
    }

    @Override
    public boolean mouseClicked(double mouseX, double mouseY, int button) {
        if (button != 0) return super.mouseClicked(mouseX, mouseY, button);
        int mx = (int) mouseX;
        int my = (int) mouseY;

        if (activeTab == Tab.DISPLAY) {
            int target = getTextTargetAt(mx, my);
            if (target != Integer.MIN_VALUE) {
                activeTextTarget = target;
                EditBox box = getActiveTextBox();
                if (box != null) {
                    focusActiveTextBox();
                    textDragSelecting = true;
                    this.setDragging(true);
                    textDragAnchor = charIndexAt(target, mx);
                    box.setCursorPosition(textDragAnchor);
                    box.setHighlightPos(textDragAnchor);
                    return true;
                }
            }
        }

        if (activeTab == Tab.DISPLAY && handleFormattingToolbarClick(mx, my)) return true;

        Tab tab = getClickedTab(mx, my);
        if (tab != null) { setTab(tab); return true; }

        return super.mouseClicked(mouseX, mouseY, button);
    }

    @Override
    public boolean mouseDragged(double mouseX, double mouseY, int button, double dragX, double dragY) {
        if (activeTab == Tab.DISPLAY && textDragSelecting) {
            EditBox box = getActiveTextBox();
            if (box != null) {
                int index = charIndexAt(activeTextTarget, (int) mouseX);
                box.setCursorPosition(index);
                box.setHighlightPos(textDragAnchor);
                focusActiveTextBox();
                return true;
            }
        }
        return super.mouseDragged(mouseX, mouseY, button, dragX, dragY);
    }

    @Override
    public boolean mouseReleased(double mouseX, double mouseY, int button) {
        textDragSelecting = false;
        this.setDragging(false);
        return super.mouseReleased(mouseX, mouseY, button);
    }

    private boolean handleFormattingToolbarClick(int mouseX, int mouseY) {
        int x = toolbarX();
        int y = uiY() + headerH() - 30;
        if (clicked(mouseX, mouseY, x, y, 25, 25)) { applyStyle(FormatType.BOLD); return true; }
        if (clicked(mouseX, mouseY, x + 32, y, 25, 25)) { applyStyle(FormatType.ITALIC); return true; }
        if (clicked(mouseX, mouseY, x + 64, y, 25, 25)) { applyStyle(FormatType.UNDERLINE); return true; }
        if (clicked(mouseX, mouseY, x + 96, y, 25, 25)) { applyStyle(FormatType.STRIKETHROUGH); return true; }
        if (clicked(mouseX, mouseY, x + 128, y, 25, 25)) { applyStyle(FormatType.OBFUSCATED); return true; }

        int colorX = x + 174;
        int colorY = y + 4;
        ChatFormatting[] colors = getColorCodes();
        for (int i = 0; i < colors.length; i++) {
            if (clicked(mouseX, mouseY, colorX + i * 18, colorY, 16, 16)) { applyColor(colors[i]); return true; }
        }
        if (clicked(mouseX, mouseY, colorX + colors.length * 18 + 18, colorY, 16, 16)) { openCustomColorPicker(); return true; }
        return false;
    }

    private void applyStyle(FormatType type) {
        SelectedRange selected = getSelectedActiveRange();
        if (selected == null) { showMessage("Сначала выдели текст."); focusActiveTextBox(); return; }
        List<TextFormatRange> formats = getActiveFormats();
        TextFormatRange exact = null;
        for (TextFormatRange range : formats) {
            if (range.type == type && range.start == selected.start && range.end == selected.end) { exact = range; break; }
        }
        if (exact != null) formats.remove(exact);
        else formats.add(new TextFormatRange(selected.start, selected.end, type, null));
        focusActiveTextBox();
    }

    private void openCustomColorPicker() {
        SelectedRange selected = getSelectedActiveRange();
        if (selected == null) { showMessage("Сначала выдели текст."); focusActiveTextBox(); return; }
        Minecraft.getInstance().setScreen(new ColorPickerScreen(this, customTextColor, rgb -> {
            customTextColor = rgb & 0xFFFFFF;
            applyCustomColor(selected, customTextColor);
            focusActiveTextBox();
        }));
    }

    private void applyCustomColor(SelectedRange selected, int rgb) {
        removeIntersectingColors(selected);
        getActiveFormats().add(new TextFormatRange(selected.start, selected.end, FormatType.COLOR, null, rgb & 0xFFFFFF));
    }

    private void applyColor(ChatFormatting color) {
        SelectedRange selected = getSelectedActiveRange();
        if (selected == null) { showMessage("Сначала выдели текст."); focusActiveTextBox(); return; }
        removeIntersectingColors(selected);
        getActiveFormats().add(new TextFormatRange(selected.start, selected.end, FormatType.COLOR, color));
        focusActiveTextBox();
    }

    private void removeIntersectingColors(SelectedRange selected) {
        List<TextFormatRange> formats = getActiveFormats();
        List<TextFormatRange> additions = new ArrayList<>();
        Iterator<TextFormatRange> iterator = formats.iterator();
        while (iterator.hasNext()) {
            TextFormatRange range = iterator.next();
            if (range.type != FormatType.COLOR || !range.intersects(selected.start, selected.end)) continue;
            iterator.remove();
            if (range.start < selected.start) additions.add(new TextFormatRange(range.start, selected.start, FormatType.COLOR, range.color, range.customColor));
            if (range.end > selected.end) additions.add(new TextFormatRange(selected.end, range.end, FormatType.COLOR, range.color, range.customColor));
        }
        formats.addAll(additions);
    }

    private SelectedRange getSelectedActiveRange() {
        EditBox box = getActiveTextBox();
        if (box == null) return null;
        String selected = box.getHighlighted();
        if (selected == null || selected.isEmpty()) return null;
        String value = box.getValue();
        int cursor = box.getCursorPosition();
        int len = selected.length();
        if (cursor - len >= 0 && value.substring(cursor - len, cursor).equals(selected)) return new SelectedRange(cursor - len, cursor);
        if (cursor + len <= value.length() && value.substring(cursor, cursor + len).equals(selected)) return new SelectedRange(cursor, cursor + len);
        int index = value.indexOf(selected);
        if (index >= 0) return new SelectedRange(index, index + len);
        return null;
    }

    private EditBox getActiveTextBox() {
        if (activeTextTarget == -1) return displayNameBox;
        if (activeTextTarget >= 0 && activeTextTarget < loreBoxes.size()) return loreBoxes.get(activeTextTarget);
        return null;
    }

    private List<TextFormatRange> getActiveFormats() {
        if (activeTextTarget == -1) return displayFormats;
        ensureLoreFormatsSize();
        if (activeTextTarget >= 0 && activeTextTarget < loreFormats.size()) return loreFormats.get(activeTextTarget);
        return displayFormats;
    }

    private void focusActiveTextBox() {
        EditBox box = getActiveTextBox();
        if (box != null) { box.setFocused(true); setFocused(box); }
    }

    private Tab getClickedTab(int mouseX, int mouseY) {
        int gap = 6;
        int tileW = (uiW() - 40 - gap * 2) / 3;
        int tileH = 56;
        int x = uiX() + 20;
        int y = uiY() + 32;
        if (clicked(mouseX, mouseY, x, y, tileW, tileH)) return Tab.BASIC;
        if (clicked(mouseX, mouseY, x + tileW + gap, y, tileW, tileH)) return Tab.DISPLAY;
        if (clicked(mouseX, mouseY, x + (tileW + gap) * 2, y, tileW, tileH)) return Tab.SETTINGS;
        return null;
    }

    private void setTab(Tab tab) {
        rememberFields();
        activeTab = tab;
        rebuildWidgets();
    }

    private int getTextTargetAt(int mouseX, int mouseY) {
        int fieldX = contentX() + 150;
        int fieldW = Math.max(300, contentRight() - fieldX - 122);
        int y = contentY() + 18;
        if (clicked(mouseX, mouseY, fieldX, y, fieldW, 20)) return -1;
        int loreY = y + 42;
        for (int i = 0; i < savedLoreLines.size(); i++) if (clicked(mouseX, mouseY, fieldX, loreY + i * 38, fieldW, 20)) return i;
        return Integer.MIN_VALUE;
    }

    private int charIndexAt(int target, int mouseX) {
        EditBox box = target == -1 ? displayNameBox : (target >= 0 && target < loreBoxes.size() ? loreBoxes.get(target) : null);
        if (box == null) return 0;
        int fieldX = contentX() + 150;
        String text = box.getValue();
        int rel = mouseX - fieldX - 4;
        if (rel <= 0) return 0;
        if (rel >= font.width(text)) return text.length();
        return font.plainSubstrByWidth(text, rel).length();
    }

    private int uiW() { return Math.min(1020, this.width - 36); }
    private int uiH() { return Math.min(600, this.height - 36); }
    private int uiX() { return (this.width - uiW()) / 2; }
    private int uiY() { return (this.height - uiH()) / 2; }
    private int headerH() { return 102; }
    private int contentX() { return uiX() + 28; }
    private int contentY() { return uiY() + headerH() + 22; }
    private int contentRight() { return uiX() + uiW() - 28; }
    private int toolbarX() { return Math.max(uiX() + 20, Math.min(uiX() + uiW() - 650, uiX() + 270)); }

    private void save() {
        rememberFields();
        if (activeTab == Tab.BASIC) saveBasic();
        else if (activeTab == Tab.DISPLAY) saveDisplay();
        else onClose();
    }

    private void saveBasic() {
        if (savedItemId == null || savedItemId.isBlank()) { showMessage("ID предмета пустой."); return; }
        int count = parseInt(savedCount, previewStack.getCount());
        int damage = (!unbreakable && isItemDamageable(savedItemId)) ? parseInt(savedDamage, previewStack.getDamageValue()) : 0;
        count = Math.max(1, Math.min(99, count));
        damage = Math.max(0, damage);
        runServerCommand("ibe basic " + savedItemId + " " + count + " " + damage + " " + unbreakable);
        onClose();
    }

    private void saveDisplay() {
        if (savedDisplayName == null || savedDisplayName.isBlank()) runServerCommand("ibe nameb64 clear");
        else runServerCommand("ibe nameb64 " + encodeForCommand(buildLegacyText(savedDisplayName, displayFormats)));

        List<String> lore = new ArrayList<>();
        ensureLoreFormatsSize();
        for (int i = 0; i < savedLoreLines.size(); i++) {
            String line = savedLoreLines.get(i);
            if (line != null && !line.isBlank()) lore.add(buildLegacyText(line, loreFormats.get(i)));
        }
        if (lore.isEmpty()) runServerCommand("ibe loreb64 clear");
        else runServerCommand("ibe loreb64 " + encodeForCommand(String.join("\\n", lore)));
        onClose();
    }

    private String encodeForCommand(String text) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(text.getBytes(StandardCharsets.UTF_8));
    }

    private String buildLegacyText(String text, List<TextFormatRange> formats) {
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < text.length(); i++) {
            String codes = legacyCodesAt(i, formats);
            if (!codes.isEmpty()) out.append('§').append('r').append(codes);
            out.append(text.charAt(i));
        }
        return out.toString();
    }

    private String legacyCodesAt(int index, List<TextFormatRange> formats) {
        StringBuilder codes = new StringBuilder();
        ChatFormatting color = null;
        Integer customColor = null;
        boolean bold = false, italic = false, underline = false, strike = false, obfuscated = false;
        for (TextFormatRange range : formats) {
            if (!range.contains(index)) continue;
            if (range.type == FormatType.COLOR) { color = range.color; customColor = range.customColor; }
            else if (range.type == FormatType.BOLD) bold = true;
            else if (range.type == FormatType.ITALIC) italic = true;
            else if (range.type == FormatType.UNDERLINE) underline = true;
            else if (range.type == FormatType.STRIKETHROUGH) strike = true;
            else if (range.type == FormatType.OBFUSCATED) obfuscated = true;
        }
        if (customColor != null) codes.append("§x").append(String.format("%06X", customColor & 0xFFFFFF));
        else if (color != null) codes.append('§').append(color.getChar());
        if (bold) codes.append("§l");
        if (italic) codes.append("§o");
        if (underline) codes.append("§n");
        if (strike) codes.append("§m");
        if (obfuscated) codes.append("§k");
        return codes.toString();
    }

    private void resetDamageField() {
        if (damageBox == null) return;
        if (unbreakable) {
            damageBox.setValue("");
            damageBox.active = false;
            damageBox.setEditable(false);
            return;
        }
        if (isCurrentInputDamageable()) {
            savedDamage = previewStack.isDamageableItem() ? String.valueOf(previewStack.getDamageValue()) : "0";
            damageBox.setValue(savedDamage);
        } else {
            savedDamage = "Нет";
            damageBox.setValue("Нет");
        }
    }

    private void rememberFields() {
        if (itemIdBox != null) savedItemId = itemIdBox.getValue().trim();
        if (countBox != null) savedCount = countBox.getValue().trim();
        if (damageBox != null && !"Недоступно".equals(damageBox.getValue().trim())) savedDamage = damageBox.getValue().trim();
        if (displayNameBox != null) savedDisplayName = displayNameBox.getValue();
        for (int i = 0; i < loreBoxes.size() && i < savedLoreLines.size(); i++) savedLoreLines.set(i, loreBoxes.get(i).getValue());
    }

    private void ensureLoreFormatsSize() {
        while (loreFormats.size() < savedLoreLines.size()) loreFormats.add(new ArrayList<>());
        while (loreFormats.size() > savedLoreLines.size()) loreFormats.remove(loreFormats.size() - 1);
    }

    private void updateDamageBoxState() {
        if (damageBox == null) return;

        if (unbreakable) {
            damageBox.active = false;
            damageBox.setEditable(false);
            if (!damageBox.getValue().isEmpty()) damageBox.setValue("");
            return;
        }

        boolean damageable = isCurrentInputDamageable();
        damageBox.active = damageable;
        damageBox.setEditable(damageable);
        if (!damageable) {
            if (!"Нет".equals(damageBox.getValue())) damageBox.setValue("Нет");
        } else if ("Нет".equals(damageBox.getValue()) || "Недоступно".equals(damageBox.getValue())) {
            damageBox.setValue("0");
        }
    }

    private boolean isCurrentInputDamageable() {
        String id = itemIdBox != null ? itemIdBox.getValue().trim() : savedItemId;
        return isItemDamageable(id);
    }

    private boolean isItemDamageable(String rawId) {
        Item item = getItemById(rawId);
        return item != null && item != Items.AIR && new ItemStack(item).isDamageableItem();
    }

    private Item getItemById(String rawId) {
        if (rawId == null || rawId.isBlank()) return null;
        try {
            ResourceLocation id = ResourceLocation.parse(rawId);
            return BuiltInRegistries.ITEM.getOptional(id).orElse(null);
        } catch (Exception ignored) {
            return null;
        }
    }

    private int parseInt(String value, int fallback) {
        try { return Integer.parseInt(value.trim()); }
        catch (Exception ignored) { return fallback; }
    }

    private void runServerCommand(String command) {
        Minecraft minecraft = Minecraft.getInstance();
        if (minecraft.player != null && minecraft.player.connection != null) minecraft.player.connection.sendCommand(command);
    }

    private void showMessage(String text) {
        Minecraft minecraft = Minecraft.getInstance();
        if (minecraft.player != null) minecraft.player.displayClientMessage(Component.literal(text), false);
    }

    private boolean clicked(int mouseX, int mouseY, int x, int y, int w, int h) {
        return mouseX >= x && mouseX < x + w && mouseY >= y && mouseY < y + h;
    }

    private boolean isHovered(int mouseX, int mouseY, int x, int y, int w, int h) {
        return clicked(mouseX, mouseY, x, y, w, h);
    }

    @Override
    public boolean isPauseScreen() { return false; }

    private enum Tab { BASIC, DISPLAY, SETTINGS }
    private enum FormatType { COLOR, BOLD, ITALIC, UNDERLINE, STRIKETHROUGH, OBFUSCATED }
    private record SelectedRange(int start, int end) { }

    private static final class TextFormatRange {
        private final int start;
        private final int end;
        private final FormatType type;
        private final ChatFormatting color;
        private final Integer customColor;

        private TextFormatRange(int start, int end, FormatType type, ChatFormatting color) {
            this(start, end, type, color, null);
        }

        private TextFormatRange(int start, int end, FormatType type, ChatFormatting color, Integer customColor) {
            this.start = Math.min(start, end);
            this.end = Math.max(start, end);
            this.type = type;
            this.color = color;
            this.customColor = customColor;
        }

        private boolean contains(int index) { return index >= start && index < end; }
        private boolean intersects(int otherStart, int otherEnd) { return this.start < otherEnd && this.end > otherStart; }
    }
}
