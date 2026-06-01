IBE Editor installer package
===========================

Как собрать пакет для пользователя:

1. Собери мод:
   gradlew build

2. Возьми jar из:
   build\libs\

3. Положи jar сюда:
   distribution\windows\mods\

4. Отдай пользователю всю папку:
   distribution\windows\

Как пользователь устанавливает:

1. Запускает install.bat
2. Скрипт скачает NeoForge 1.21.4, установит профиль клиента, скопирует мод в .minecraft\mods
3. На рабочем столе появится ярлык "IBE Editor Minecraft"
4. Ярлык открывает официальный Minecraft Launcher
5. В Launcher надо выбрать профиль NeoForge 1.21.4 и нажать Play

Важно:
- Скрипт не распространяет Minecraft и NeoForge внутри архива, а скачивает NeoForge с официального Maven.
- Нужен установленный Minecraft Launcher.
- Нужна Java 21 в PATH для запуска NeoForge installer.
