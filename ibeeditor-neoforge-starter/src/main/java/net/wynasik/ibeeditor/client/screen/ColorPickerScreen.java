package net.wynasik.ibeeditor.client.screen;

import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.GuiGraphics;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.EditBox;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.network.chat.Component;
import net.wynasik.ibeeditor.client.ClientVisualFix;

import java.util.function.IntConsumer;

public class ColorPickerScreen extends Screen {
    private static final int WHITE = 0xFFFFFFFF;
    private static final int GRAY = 0xFFAAAAAA;
    private static final int BG = 0xFF080808;
    private static final int PANEL = 0xFF050505;
    private static final int BORDER = 0xFF888888;

    private final Screen parent;
    private final IntConsumer onSelected;

    private EditBox hexBox;
    private int color;

    public ColorPickerScreen(Screen parent, int startColor, IntConsumer onSelected) {
        super(Component.literal("RGB цвет"));
        ClientVisualFix.apply();
        this.parent = parent;
        this.onSelected = onSelected;
        this.color = startColor & 0xFFFFFF;
    }

    @Override
    protected void init() {
        ClientVisualFix.apply();

        int x = panelX();
        int y = panelY();

        this.hexBox = new EditBox(this.font, x + 118, y + 43, 110, 20, Component.literal("HEX"));
        this.hexBox.setMaxLength(7);
        this.hexBox.setValue(toHex(color));
        this.hexBox.setResponder(value -> this.color = parseHex(value, this.color) & 0xFFFFFF);
        this.addRenderableWidget(this.hexBox);

        addChannelButtons(x + 72, y + 82, 0);
        addChannelButtons(x + 72, y + 116, 1);
        addChannelButtons(x + 72, y + 150, 2);

        this.addRenderableWidget(Button.builder(Component.literal("Отмена"), button -> Minecraft.getInstance().setScreen(parent))
                .bounds(x + 55, y + 205, 125, 22)
                .build());

        this.addRenderableWidget(Button.builder(Component.literal("Готово"), button -> applyAndClose())
                .bounds(x + 220, y + 205, 125, 22)
                .build());

        this.setInitialFocus(this.hexBox);
    }

    private void addChannelButtons(int x, int y, int channel) {
        this.addRenderableWidget(Button.builder(Component.literal("-16"), button -> changeChannel(channel, -16))
                .bounds(x, y, 42, 20)
                .build());
        this.addRenderableWidget(Button.builder(Component.literal("-1"), button -> changeChannel(channel, -1))
                .bounds(x + 47, y, 36, 20)
                .build());
        this.addRenderableWidget(Button.builder(Component.literal("+1"), button -> changeChannel(channel, 1))
                .bounds(x + 168, y, 36, 20)
                .build());
        this.addRenderableWidget(Button.builder(Component.literal("+16"), button -> changeChannel(channel, 16))
                .bounds(x + 209, y, 42, 20)
                .build());
    }

    private void changeChannel(int channel, int delta) {
        this.color = parseHex(hexBox.getValue(), color) & 0xFFFFFF;

        int r = (color >> 16) & 255;
        int g = (color >> 8) & 255;
        int b = color & 255;

        if (channel == 0) r = clamp(r + delta);
        if (channel == 1) g = clamp(g + delta);
        if (channel == 2) b = clamp(b + delta);

        this.color = (r << 16) | (g << 8) | b;
        this.hexBox.setValue(toHex(this.color));
    }

    private void applyAndClose() {
        this.color = parseHex(hexBox.getValue(), color) & 0xFFFFFF;
        onSelected.accept(this.color);
        Minecraft.getInstance().setScreen(parent);
    }

    @Override
    public void render(GuiGraphics guiGraphics, int mouseX, int mouseY, float partialTick) {
        int x = panelX();
        int y = panelY();
        int w = panelW();
        int h = panelH();

        guiGraphics.fill(0, 0, this.width, this.height, BG);
        guiGraphics.fill(x, y, x + w, y + h, PANEL);
        guiGraphics.fill(x, y, x + w, y + 2, BORDER);
        guiGraphics.fill(x, y + h - 2, x + w, y + h, 0xFF111111);
        guiGraphics.fill(x, y, x + 2, y + h, BORDER);
        guiGraphics.fill(x + w - 2, y, x + w, y + h, 0xFF111111);

        int parsed = parseHex(hexBox == null ? toHex(color) : hexBox.getValue(), color) & 0xFFFFFF;
        int r = (parsed >> 16) & 255;
        int g = (parsed >> 8) & 255;
        int b = parsed & 255;

        guiGraphics.drawCenteredString(this.font, this.title, this.width / 2, y + 12, WHITE);
        guiGraphics.drawString(this.font, "HEX", x + 78, y + 49, WHITE, false);

        // Большой предпросмотр цвета.
        guiGraphics.fill(x + 250, y + 37, x + 335, y + 66, 0xFFFFFFFF);
        guiGraphics.fill(x + 252, y + 39, x + 333, y + 64, 0xFF000000 | parsed);

        drawChannel(guiGraphics, "R", r, x + 42, y + 88, 0xFFFF5555);
        drawChannel(guiGraphics, "G", g, x + 42, y + 122, 0xFF55FF55);
        drawChannel(guiGraphics, "B", b, x + 42, y + 156, 0xFF5555FF);

        super.render(guiGraphics, mouseX, mouseY, partialTick);
    }

    private void drawChannel(GuiGraphics guiGraphics, String name, int value, int x, int y, int color) {
        guiGraphics.drawString(this.font, name, x, y, color, false);
        guiGraphics.drawString(this.font, String.valueOf(value), x + 130, y, GRAY, false);
    }

    private int panelW() {
        return 400;
    }

    private int panelH() {
        return 245;
    }

    private int panelX() {
        return (this.width - panelW()) / 2;
    }

    private int panelY() {
        return (this.height - panelH()) / 2;
    }

    private static int parseHex(String raw, int fallback) {
        if (raw == null) return fallback;
        String s = raw.trim();
        if (s.startsWith("#")) s = s.substring(1);
        if (s.length() != 6) return fallback;
        try {
            return Integer.parseInt(s, 16) & 0xFFFFFF;
        } catch (NumberFormatException ignored) {
            return fallback;
        }
    }

    private static String toHex(int color) {
        return String.format("#%06X", color & 0xFFFFFF);
    }

    private static int clamp(int value) {
        return Math.max(0, Math.min(255, value));
    }

    @Override
    public boolean isPauseScreen() {
        return false;
    }
}
