# Scapegoat — страничка на itch.io

## Как создать страничку (по шагам)

1. Открой <https://itch.io> → войди → справа сверху **Dashboard** → **Create new project**.
2. **Title:** `Scapegoat`. **Project URL:** например `scapegoat` (станет `твой-ник.itch.io/scapegoat`).
3. **Classification:** Kind of project = **HTML**. Ниже поставь галочку
   **«This project is played in a browser»**, если itch её показывает отдельно.
4. **Uploads:** **Upload files** → выбери `D:\shift-jam\build\scapegoat_web.zip`.
   Дождись, пока статус станет **Success**.
   - В строке файла поставь галочку **«This file will be played in the browser»**.
   - **Удали старый файл**, если он там есть, иначе itch может запускать старую версию.
5. Раздел **Embed options** (появляется после загрузки):
   - **Viewport width × height:** `960` × `540`;
   - галочка **Fullscreen button**;
   - «Mobile friendly» оставь выключенным (управление мышью).
6. **Cover image:** `630 × 500`. Загрузи свою картинку (промпт — в `COVER.md`).
7. **Screenshots:** добавь 3–5 кадров из игры. Готовые лежат в `refs/`:
   `court_play.png`, `court_reveal.png`, `court_select.png`, `court_title.png`, `tutg_houses.png`.
8. **Genre:** Card Game, Strategy. **Tags:** `godot`, `card-game`, `medieval`, `pixel-art`,
   `dark`, `strategy`, `singleplayer`, `short`.
9. **Description:** вставь блок «Description» ниже. Заголовки делай через `##`.
10. **Pricing:** **No payments** (для джема). **Visibility & access:** Public.
11. Нажми **Save** внизу страницы.
12. Отправка в джем: открой страницу джема → **Submit your project** → выбери Scapegoat → **Submit**.
    Это делается со страницы джема, а не из настроек проекта.
13. Проверь: открой страницу игры и нажми **Ctrl+F5**. Игра должна запуститься в окне на странице.

## Title

Scapegoat

## Short description / tagline

The king's decrees must succeed — or someone takes the blame. Help, sabotage, and make sure it never lands on you.

## Description

### About

A petty, poisonous court. The king issues a decree every day, and someone has to carry it out. If a decree fails, the blame falls on its executor — and three blames mean the axe.

You are one of six courtiers. Everyone at the table wants something, and nothing is done alone.

### How it works

- Each day the king issues one decree. Its executor must push it through: their skill, plus the cards played on it, against the difficulty.
- Everyone else secretly puts cards in — help or sabotage. You never know what is in the pile until the reveal.
- **The same card works both ways.** Your Influence helps your own decree and hurts someone else's. That is the shift: know when to help and when to ruin.
- Pass a decree and you get rewards, coins and the king's favour. Fail, and the executor takes the blame. Three blames and you are executed.
- The city's contentment and the threat of war are shared. At zero contentment, or full war, everyone loses.
- Coins buy buildings: income, extra cards, passive powers. A rival's building can be bought out from under them — for a price.
- Every courtier has a secret goal. Reach the end of the story alive, with yours fulfilled.

### Features

- Six playable courtiers, each with their own skills, personal card and starting building
- A story in six acts, two crises and a finale — roughly 20 decrees, 10–15 minutes per run
- Bots with their own agendas, a coup meter and long memories
- A short tutorial that walks you through your first decree
- English and Russian, with volume and screen-effect settings in game

### Controls

Mouse only.

- **F11** — fullscreen
- **Esc** — settings
- **Shift** over a card — read the full text

### Jam note

Made for **[НАЗВАНИЕ ДЖЕМА]** — theme "Shift". So: shift the blame.

### Credits

Music: "Throne Room" by Of Far Different Nature (CC-BY 4.0), "King's Feast" and "The Bard's Tale" by RandomMind (CC0) — all from opengameart.org.
