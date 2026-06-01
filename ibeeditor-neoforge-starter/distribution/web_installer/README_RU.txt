IBE Editor Web Installer
========================

Что делает:
1. Скачивает jar мода с GitHub Releases.
2. Копирует jar в %APPDATA%\.minecraft\mods.
3. Скачивает NeoForge installer с официального Maven NeoForge.
4. Устанавливает NeoForge в %APPDATA%\.minecraft\versions.

Перед использованием ОБЯЗАТЕЛЬНО отредактируй install_from_web.ps1:

$GitHubRepo = "YOUR_GITHUB_NAME/YOUR_REPO_NAME"

замени на свой репозиторий, например:

$GitHubRepo = "skadi/ibeeditor-neoforge"

В GitHub репозитории должен быть Release, а в assets релиза должен быть jar мода.

Если хочешь прямую ссылку на jar, заполни:

$ModDirectUrl = "https://github.com/USER/REPO/releases/download/TAG/MOD.jar"

Запуск:
install_from_web.bat

Важно:
- Нужна Java 21 в PATH.
- Нужен интернет.
- TLauncher должен запускать профиль NeoForge 1.21.4.
