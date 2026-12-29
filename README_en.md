![1714709371529](https://github.com/include-xb/LuoPulse_Adornment/blob/main/ReadmeAssets/1714709371529.jpg)

---

\| **[简体中文](README.md)** | **English** |

# Luo Pulse: Adornment 洛之动脉：缤纷繁饰 🩺

> 机械的心率带动血肉的共鸣        —— COPY《为了你唱下去》
> 
> Steel pulse ignites the beat. Flesh and blood answers the heat.
> 
> 艺术家与 ta 们的爱万岁!              —— 雨狸《塔与少女的无题诗》
> 
> Viva los artistas y su amor!

**Luo Pulse: Adornment** is a fan-made, non-commercial rhythm game of Chinese virtual singers.

## Theme 🎞️

We aim to fill the gap in the games themed around Chinese virtual singers. Furthermore, we hope more people could see our game and learn about the culture of Vocaloid China (VC).

Meanwhile, we also hope that friends who are familiar with virtual singers but not very familiar with Vocaloid Producers, can have a deeper understanding of VC. In our opinion, producers and the background of the song are of equal importance to virtual singers themselves.

For this reason, Luo Pulse will use more "narrative" methods to tell the stories of VC.

## Tracklist 🎹

*(This list of songs below are used during developing and testing. Final tracks subject to change)*

| Title                                                                                             | Producer                                                                            | Vocalist(s)                                          | Release date (bilibili) | Authorization Status (25.07.28) |
| ------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- | ---------------------------------------------------- | ----------------------- | ------------------------------- |
| [最初日](https://www.bilibili.com/video/BV1RB4y1i7Qv/?vd_source=dfcfa9860eb55a98f868b5b13704612f)    | [阿良良木健](https://space.bilibili.com/112428)                                          | [洛天依](https://space.bilibili.com/36081646)           | 2022-07-10              | ✔️                              |
| [绝体绝命](https://www.bilibili.com/video/BV1HW411T741/?vd_source=dfcfa9860eb55a98f868b5b13704612f)   | [阿良良木健](https://space.bilibili.com/112428)                                          | [洛天依](https://space.bilibili.com/36081646)           | 2018-04-04              | ✔️                              |
| [为了你唱下去](https://www.bilibili.com/video/BV1ts411y7FY/?vd_source=dfcfa9860eb55a98f868b5b13704612f) | [COPY](https://space.bilibili.com/396194)                                           | [洛天依](https://space.bilibili.com/36081646)           | 2016-07-12              | ✔️                              |
| [春风来](https://www.bilibili.com/video/BV1vx411h7dV/?vd_source=dfcfa9860eb55a98f868b5b13704612f)    | [阿良良木健](https://space.bilibili.com/112428)                                          | [洛天依](https://space.bilibili.com/36081646)           | 2017-06-21              | ✔️                              |
| [四重罪孽](https://www.bilibili.com/video/BV1us411X7hb/?vd_source=dfcfa9860eb55a98f868b5b13704612f)   | [DELA](https://space.bilibili.com/358606) & [雨狸](https://space.bilibili.com/605473) | [洛天依]() & [言和](https://space.bilibili.com/406948276) | 2016-03-26              | ✔️                              |

## Gameplay Section 🎮

This project is developed with Godot 4.8 (Forward+). Scenes and their scripts live together: each scene has its own folder named after it (e.g. `Scene/Ui/Menu/MainMenu/MainMenu.tscn` with `MainMenu.gd`), core gameplay code is under `Scene/Core/` (`Gameplay/`, `Column/`, `NoteTemplate/`), and shared scripts without their own scene sit in the matching category folder (e.g. `Scene/GameManager/TimeManager.gd`, `Scene/GameManager/ApiKey.gd`).

The song package format for Luo Pulse is as follows:

```bash
1-Step-on-your-heart.lpz    # order-title.lpz (.zip)
    ├────── chart.lp    # .json
    ├────── audio.ogg    # (format may change)
    ├────── cover.png
    └────── video.ogv    # not a must
```

> The Sympathy (mainline) song list is sorted by the numeric prefix in ascending order: `1-...` is the first song, `2-...` the second, and `10-...` comes after `9-...`. Files without an `order-` prefix are placed last.

The chart file format is structured as follows:

```javascript
{
    "General": {
        "ID": "xin_yin",         // stable song ID (recommended; never change/reuse once released; falls back to Title if omitted)
        "Title": "title",        // the title need NOT match song package filename
        "Artist": "...",         // producer (shown under the "作词/作曲/编曲" label in song select)
        "Vocalist": "...",       // vocalist
        "Creator": "...",        // chart creator
        "Chapter": 1,            // chapter number 1 ~ 5, shown as "ChapterⅠ. 序曲" etc.
        "BPM": 80,
        "Preview": 3000,        // play at 3000ms when previewing
        "PreviewEnd": 10000,    // end at 10000ms when previewing (omit or -1 to play to the end)
        "Crystal": 40,           // crystal number needed to unlock the song (default 10)
        "Difficulty": "EZ",        // difficulty: EZ(easy), NM(normal), HD(hard); currently unused
        "Version": "1.0"        // currently unused
    },
    "HitObjects": [
        {
            "type": "tap",        // tap (blue key)
            "time": 1000,        // msec, when the note reaches the judgment line
            "column": 1            // column 1 ~ 4
        },
        {
            "type": "drag",        // drag (yellow key)
            "time": 1000,
            "column": 2
        },
        {
            "type": "release",    // release (red key: hold the track, release at the judgment line)
            "time": 1000,
            "column": 3
        },
        {
            "type": "hold",        // hold (long press)
            "time": 1000,
            "column": 4,
            "duration": 1500    // duration of the hold (msec)
        },
        {
            "type": "heart",       // heart (judged like a tap; unrelated to the heart effect in Effects)
            "time": 1500,
            "column": 2
        }
    ],
    "Effects": [                // optional; omitted means no chart effects
        {
            "type": "change",     // change: swaps the columns; restored when duration ends
            "time": 3000,        // msec, when the effect starts (relative to the song start)
            "duration": 4000,    // msec, how long the effect lasts
            "changed": [ 2, 3, 4, 1 ]    // length must equal track count; each entry is 1 ~ track count: changed[slot] = track number (1-based)
        },
        {
            "type": "heart",      // heart: change plus tighter judgment windows, an ECG and a blood-red screen-edge vignette
            "time": 5000,
            "duration": 3000,
            "changed": [ 3, 4, 1, 2 ]    // [ 1, 2, 3, 4 ] tightens judgment and shows visuals without swapping
        }
    ]
}
```

Chart effects (the `Effects` section, parallel to `HitObjects`):

- `change`: moves each track along x to another slot; restored when `duration` ends.
- `heart`: a superset of `change` — it also tightens the judgment windows and fades in an ECG and a blood-red screen-edge vignette, both driven by the player's hits and misses.
- `changed` may repeat or omit tracks: a repeated value uses its first occurrence, and a track that does not appear stays in its original slot. Two tracks can therefore overlap in one slot, and they are judged together. For example, `[1,2,4,4]`: track 4 goes to slot 3, while track 3 stays in its original slot (also slot 3), so they overlap; slot 4 stays empty.

The user's data is structured as follows (unlock records store sets of stable IDs, never counts or indices; legacy saves are migrated automatically on launch):

```javascript
{
    "username": "源来是小白",    // username
    "is_first_open": true,      // first-open flag
    "crystal": 25,              // crystals
    "unlocked_song_ids": [      // unlocked mainline songs (stable song IDs, order is irrelevant)
        "心印"
    ],
    "unlocked_fragment_ids": [  // unlocked fragments (stable IDs from fragments.json)
        "prologue",
        "rainy_day"
    ],
    "avatar_index": 0,          // index of the selected avatar
    "max_accuracy": {}          // best accuracy per song (key: stable song ID, value: 0 ~ 1)
}
```

The game config file is structured as follows:

```javascript
{
    "if_play_start_animation": true,    // whether to play the start animation
    "is_auto_update_package": true,     // whether to auto-update song packages on launch
    "offset": 0,                        // chart offset (msec, -200 ~ 200)
    "speed": 10,                        // note speed (-20 ~ 20)
    "version": "0.0.0.1",
    "volume_bg": 60,                    // volume of background music
    "volume_note": 70,                  // volume of the note hit sound
    "volume_song": 70,                  // volume of the song
    "volume_ui": 60                     // volume of UI
}
```

## Discussion 📅

[Complete questionnaire ](https://www.wjx.top/vm/wpPPzRs.aspx)to join credits.

Player QQ group:`638522101`

### Package submissions 📄📌

Please use [Editor of LuoPulse](https://github.com/Thirhythm/LPEditor). Once your chart is finished, you can submit it in the following ways: 

- Email the package to 1330625393@qq.com

- Contact 源来是小白, send to me directly. The way to contact me is below.

### Support 💌

If you like our project, give us a ⭐ on GitHub!

Follow developers on Bilibili:

- [源来是小白](https://space.bilibili.com/1640232445) 
- [拾三律](https://space.bilibili.com/1913343200)

## Development 🖥️

### Clone the repository 🗂️

```bash
git clone https://github.com/include-xb/LuoPulse_Adornment.git
cd LuoPulse_Adornment
```

### Download Godot Engine⚙️

Pay attention that the version of Godot is 4.8.

[Godot Official Website](https://godotengine.org/)

[Godot 4.8 Download Page](https://godotengine.org/download/windows/)

### Further inquiries

If you have any other questions about Luo Pulse, please feel free to contact: [源来是小白](https://space.bilibili.com/1640232445) 
