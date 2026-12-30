<div align="center">
    <a href="#" title="Logo"><img src="image/README/logo.png" alt="Logo" height="95"></a>
    <h2>VLC-Clip-Cutter</h2>
</div>

Trim video clips directly within VLC Player. Set start and end points from a floating control panel and save the clip with FFmpeg. Streams are copied rather than re-encoded, so there is no loss of quality.

### Features ✨

- Set start and end points from the current playback position, or enter them manually.
- Nudge either point by one second, and jump directly to the start or end points with **Go**.
- See the selection on a coloured timeline, along with the clip length.
- Export in the background, next to the source video.
- Update timestamped file names to match the start of the clip.

### Requirements ⚓

- VLC 3.x
- FFmpeg

#### FFmpeg Installation

- Windows (WinGet or Chocolatey)

  ```
  winget install ffmpeg
  ```

  ```
  choco install ffmpeg
  ```

- macOS (Homebrew)

  ```
  brew install ffmpeg
  ```

- Linux

  ```
  sudo apt-get install ffmpeg
  ```

The extension checks common install locations, then falls back to your system `PATH`.

### Installation ⚡

1. Download `clip_cutter.lua`.
2. Copy it into VLC's extensions directory, creating the directory if needed:

   | System | Directory |
   |---|---|
   | Windows | `%APPDATA%\vlc\lua\extensions\` |
   | macOS | `~/Library/Application Support/org.videolan.vlc/lua/extensions/` |
   | Linux | `~/.local/share/vlc/lua/extensions/` |

3. Restart VLC.

### Usage 🍴

![Clip Cutter panel](image/README/img.png)

1. Open a video file stored on your computer.
2. Activate the extension from **View > Clip Cutter**.
3. Play or seek to the start of your clip and click **Set Start**.
4. Move to the end of your clip and click **Set End**.
5. Click **Save Clip**.

The timeline shows the location of the start and end points. The start point is marked in green, the end point is marked in red, and the space between them is shown in orange.

#### Output files

Clips are saved in the same folder as the source video:

```
<name>_clip_<date and time of saving>.<extension>
```

If the source name starts with a timestamp in the format `YYYY-MM-DD HH-MM-SS`, that timestamp is advanced by the clip's start point (whole seconds).

For example, a clip starting at `01:00:10` in `2026-11-24 22-46-54.mp4` is saved as:

```
2026-11-24 23-47-04_clip_<date and time of saving>.mp4
```

### Limitations 🚧

- Cuts are made on keyframes, so a clip may begin slightly before the chosen start point.
- The extension is unable to determine whether FFmpeg ran successfully.
- On Windows, file names containing non-English characters may fail to export.

### Troubleshooting 🌠

- Check that the end point is after the start point and within the video.
- Run `ffmpeg -version` in a terminal to verify that FFmpeg is installed.
- For errors, open **Tools > Messages**, set verbosity to 2 and look for `clip_cutter`.

### Warning ⚠️

Kindly exercise caution when using this extension. As the developer, I cannot provide a guarantee of its functionality, and it may or may not perform as expected. I cannot be held responsible for any potential damages incurred. This extension is an experimental project, and its use is at your own risk.
