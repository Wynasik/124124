Как сделать EXE загрузчик без консоли
=====================================

1. Открой IBEEditorInstaller.ps1 и впиши ссылки:

   $DefaultDirectUrl = "https://github.com/USER/REPO/releases/download/v0.1.0/ibeeditor-0.1.0.jar"

   Если NeoForge installer ты тоже загрузил на GitHub, замени:

   $NeoForgeInstallerUrl = "https://github.com/USER/REPO/releases/download/v0.1.0/neoforge-21.4.157-installer.jar"

   И проверь:

   $NeoForgeVersion = "21.4.157"

2. Запусти:

   build_exe.bat

3. Скрипт установит PowerShell-модуль ps2exe и создаст:

   IBEEditorInstaller.exe

4. Этот EXE открывает только графическое окно, без черной консоли.

Важно:
- Для сборки EXE нужен интернет, чтобы скачать ps2exe из PowerShell Gallery.
- Пользователю ps2exe не нужен. Ему отдаешь только IBEEditorInstaller.exe.
- Если антивирус ругается на exe из ps2exe, это бывает с самодельными упаковщиками. Тогда лучше использовать Inno Setup.
