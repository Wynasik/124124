Universal ITE/IBE Editor Mod Installer
======================================

Этот EXE только скачивает jar мода с GitHub и кладет его в папку mods выбранной папки Minecraft.
NeoForge пользователь ставит сам в своем лаунчере.

Почему так:
- разные лаунчеры по-разному работают с versions;
- папка mods работает почти везде одинаково;
- это самый надежный вариант для TLauncher, Legacy Launcher, официального лаунчера и других.

Как настроить:
1. Открой UniversalModInstaller.ps1.
2. Найди:
   $ModJarUrl = "PASTE_MOD_JAR_URL_HERE"
3. Вставь прямую ссылку на jar мода с GitHub Release.
4. Запусти build_exe.bat.
5. Получится ITEEditorModInstaller.exe.

Пользователь:
1. Запускает EXE.
2. Выбирает папку Minecraft.
3. Нажимает Install mod.
4. В своем лаунчере выбирает NeoForge 1.21.4 и запускает.
