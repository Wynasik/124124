IBE Editor installer for TLauncher/custom launchers
===================================================

Важно:
Этот пакет НЕ обходит авторизацию и НЕ содержит Minecraft. Он только копирует мод в папку mods,
опционально запускает официальный NeoForge installer, и создаёт ярлык на TLauncher если найдёт TLauncher.exe.

Как подготовить пакет:
1. Собери мод:
   gradlew build

2. Запусти:
   distribution\tlauncher\build_package.ps1

3. Получится архив:
   IBEEditor-TLauncher-Installer.zip

Как установить пользователю:
1. Распаковать архив.
2. Запустить install.bat.
3. Указать папку .minecraft, если она не стандартная.
4. Установить NeoForge через скрипт или вручную в TLauncher.
5. Запустить TLauncher, выбрать NeoForge 1.21.4, нажать Играть.
