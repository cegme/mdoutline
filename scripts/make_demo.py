# /// script
# requires-python = ">=3.10"
# dependencies = ["loguru", "pillow", "pyte"]
# ///
"""Record the GIFs in site/ by driving Vim in a pseudo-terminal.

Run from the repository root with: uv run scripts/make_demo.py
The script types into the real plugin, reads the screen with a terminal
emulator and renders each step with Pillow, so each GIF shows actual behavior.
"""

import fcntl
import os
import pty
import select
import shutil
import struct
import termios
import time
from pathlib import Path

import pyte
from loguru import logger
from PIL import Image, ImageDraw, ImageFont

COLS, ROWS = 84, 24
CELL_W, CELL_H = 10, 20
CAPTION_H = 44
FONT_SIZE = 17
FONT_PATH = "/System/Library/Fonts/Menlo.ttc"
OUT_DIR = Path("site")
WORKDIR = Path("scripts/.demo_work")

FG = (212, 212, 212)
BG = (30, 30, 30)
CAPTION_BG = (45, 45, 48)
CAPTION_FG = (240, 240, 240)
PALETTE = {
    "black": (30, 30, 30), "red": (205, 49, 49), "green": (13, 188, 121),
    "brown": (229, 229, 16), "blue": (36, 114, 200), "magenta": (188, 63, 188),
    "cyan": (17, 168, 205), "white": (229, 229, 229),
    "brightblack": (102, 102, 102), "brightred": (241, 76, 76),
    "brightgreen": (35, 209, 139), "brightbrown": (245, 245, 67),
    "brightblue": (59, 142, 234), "brightmagenta": (214, 112, 214),
    "brightcyan": (41, 184, 219), "brightwhite": (255, 255, 255),
}


def color(name: str, default: tuple) -> tuple:
    """Convert a pyte color name or hex string to an RGB tuple.

    Args:
        name: pyte color such as "default", "red" or "5f87af".
        default: Color returned for "default".

    Returns:
        An (r, g, b) tuple.
    """
    if name == "default":
        return default
    if name in PALETTE:
        return PALETTE[name]
    try:
        return tuple(int(name[i:i + 2], 16) for i in (0, 2, 4))
    except ValueError:
        return default


class Screen(pyte.Screen):
    """Screen that ignores private SGR sequences such as Vim's ESC[>4;2m."""

    def select_graphic_rendition(self, *attrs, private=False):
        """Apply SGR attributes unless the sequence is private.

        Args:
            *attrs: SGR attribute codes.
            private: True for sequences with a private marker, which are skipped.
        """
        if not private:
            super().select_graphic_rendition(*attrs)


class Recorder:
    """Run Vim in a pty and capture one rendered frame per step."""

    def __init__(self, first_file: str) -> None:
        """Start Vim on a file in the work directory.

        Args:
            first_file: Name of the file Vim opens, relative to WORKDIR.
        """
        self.screen = Screen(COLS, ROWS)
        self.stream = pyte.ByteStream(self.screen)
        self.regular = ImageFont.truetype(FONT_PATH, FONT_SIZE, index=0)
        self.bold = ImageFont.truetype(FONT_PATH, FONT_SIZE, index=1)
        self.caption_font = ImageFont.truetype(FONT_PATH, 18, index=1)
        self.frames: list[Image.Image] = []
        self.durations: list[int] = []
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            root = Path.cwd()
            os.environ.update(TERM="xterm-256color", LANG="en_US.UTF-8", DEMO_ROOT=str(root))
            os.chdir(WORKDIR)
            os.execvp("vim", ["vim", "-u", str(root / "scripts/demo_vimrc"), "-i", "NONE",
                              "-n", first_file])
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))

    def pump(self, seconds: float) -> None:
        """Feed terminal output into the emulator for a while.

        Args:
            seconds: How long to wait for output.
        """
        end = time.time() + seconds
        while time.time() < end:
            ready, _, _ = select.select([self.fd], [], [], 0.05)
            if ready:
                try:
                    data = os.read(self.fd, 65536)
                except OSError:
                    return
                self.stream.feed(data)

    def render(self, caption: str) -> Image.Image:
        """Draw the emulator screen and a caption bar.

        Args:
            caption: Text shown under the terminal.

        Returns:
            The rendered frame.
        """
        img = Image.new("RGB", (COLS * CELL_W, ROWS * CELL_H + CAPTION_H), BG)
        draw = ImageDraw.Draw(img)
        cursor = self.screen.cursor
        for y in range(ROWS):
            row = self.screen.buffer[y]
            for x in range(COLS):
                ch = row[x]
                fg, bg = color(ch.fg, FG), color(ch.bg, BG)
                if ch.reverse or (x == cursor.x and y == cursor.y and not cursor.hidden):
                    fg, bg = bg, fg
                px, py = x * CELL_W, y * CELL_H
                if bg != BG:
                    draw.rectangle([px, py, px + CELL_W, py + CELL_H], fill=bg)
                if ch.data.strip():
                    font = self.bold if ch.bold else self.regular
                    draw.text((px, py), ch.data, fill=fg, font=font)
        top = ROWS * CELL_H
        draw.rectangle([0, top, COLS * CELL_W, top + CAPTION_H], fill=CAPTION_BG)
        draw.text((14, top + 11), caption, fill=CAPTION_FG, font=self.caption_font)
        return img

    def step(self, keys: str, caption: str, hold: float = 1.4, delay: float = 0.45) -> None:
        """Send keys, then store a frame held for a number of seconds.

        Args:
            keys: Text typed into Vim.
            caption: Caption for the frame.
            hold: Seconds the frame stays on screen.
            delay: Seconds to wait for Vim to redraw.
        """
        logger.info("keys={!r} caption={!r}", keys, caption)
        if keys:
            os.write(self.fd, keys.encode())
        self.pump(delay)
        self.frames.append(self.render(caption))
        self.durations.append(int(hold * 1000))

    def save(self, out: Path) -> None:
        """Write the GIF, with one palette built from frames across the recording.

        Args:
            out: Path of the GIF to write.
        """
        sample = self.frames[:: max(1, len(self.frames) // 6)]
        sheet = Image.new("RGB", (sample[0].width, sample[0].height * len(sample)))
        for i, frame in enumerate(sample):
            sheet.paste(frame, (0, i * frame.height))
        palette_src = sheet.quantize(colors=96, method=Image.Quantize.MEDIANCUT)
        frames = [f.quantize(palette=palette_src, dither=Image.Dither.NONE) for f in self.frames]
        frames[0].save(out, save_all=True, append_images=frames[1:],
                       duration=self.durations, loop=0, optimize=True)
        logger.info("wrote {} ({} KB)", out, out.stat().st_size // 1024)

    def quit(self) -> None:
        """Close Vim."""
        os.write(self.fd, b":qa!\r")
        self.pump(0.3)
        os.waitpid(self.pid, 0)


def tour(rec: Recorder) -> None:
    """Open, focus, jump, help, refresh on save, toggle, then LaTeX."""
    rec.step("", "Open a markdown file. The outline appears and the cursor stays in the text.", hold=2.6)
    rec.step("\\of", "\\of  moves the cursor into the outline", hold=1.6)
    rec.step("jjj", "j / k  move through the headers", hold=1.2)
    rec.step("j", "j / k  move through the headers", hold=1.2)
    rec.step("\r", "Enter  jumps to the header in the text", hold=2.0)
    rec.step("\\of", "\\of  returns to the outline", hold=1.2)
    rec.step("?", "?  shows the keys in use", hold=2.4)
    rec.step("?", "?  hides them again", hold=1.0)
    rec.step("\\of", "\\of  back to the text", hold=1.0)
    rec.step("Go\x1b:s/^/## New Section/\r", "Add a header, then save...", hold=1.4)
    rec.step(":w\r", "...and the outline refreshes on save", hold=2.4)
    rec.step("\\ot", "\\ot  toggles the outline", hold=1.4)
    rec.step("\\ot", "\\ot  brings it back", hold=1.8)
    rec.step(":e demo.tex\r", "LaTeX files get the same outline", hold=3.0)
    rec.step("\\of", "\\of  moves into the LaTeX outline", hold=1.4)
    rec.step("jj\r", "Enter jumps. The verbatim block is not listed as a heading", hold=2.6)


def latex_config(rec: Recorder) -> None:
    """Change g:outliner_tex_headers and refresh."""
    rec.step("", "Default LaTeX outline: sections and subsections", hold=2.8)
    rec.step(":let g:outliner_tex_headers = {'paragraph': 6}\r:OutlinerRefresh\r",
             "{'paragraph': 6} adds the run-in headings", hold=3.2)
    rec.step(":let g:outliner_tex_headers = {'paragraph': 6, 'mysection': 3}\r:OutlinerRefresh\r",
             "{'mysection': 3} adds a command from the class file", hold=3.2)
    rec.step(":let g:outliner_tex_headers = {'mysection': 3, 'subsection': 0}\r:OutlinerRefresh\r",
             "A level of 0 hides a command", hold=3.2)


def options(rec: Recorder) -> None:
    """Move the sidebar and change where the cursor goes on open."""
    rec.step("", "Defaults: left side, 20 columns, cursor stays in the text", hold=2.6)
    rec.step(":let g:outliner_position = 'right' | let g:outliner_width = 30\r\\ot",
             "g:outliner_position and g:outliner_width, then \\ot to close", hold=1.6)
    rec.step("\\ot", "\\ot opens it again on the right, 30 columns wide", hold=2.8)
    rec.step(":let g:outliner_focus = 1\r\\ot", "g:outliner_focus = 1, then \\ot to close", hold=1.4)
    rec.step("\\ot", "Now the cursor goes into the outline when it opens", hold=2.8)
    rec.step("jj\r", "Enter jumps to the header and returns to the text", hold=2.4)


def follow(rec: Recorder) -> None:
    """Switch buffers and delete them while the outline is open."""
    rec.step("", "The outline follows the file you are editing", hold=2.2)
    rec.step(":e demo.tex\r", "Open a LaTeX file and the outline switches to it", hold=2.4)
    rec.step(":e paper.tex\r", "Open another LaTeX file", hold=2.0)
    rec.step(":bd\r", ":bd closes the file, and the outline shows the one you land on", hold=2.4)
    rec.step(":bd\r", ":bd again, back to the markdown file", hold=2.4)
    rec.step(":bd\r", "Close the last file and the outline closes with it", hold=2.8)


SCENES = [
    ("demo.md", "demo.gif", tour),
    ("paper.tex", "latex-config.gif", latex_config),
    ("demo.md", "options.gif", options),
    ("demo.md", "follow.gif", follow),
]


def main() -> None:
    """Record every scene."""
    shutil.rmtree(WORKDIR, ignore_errors=True)
    WORKDIR.mkdir(parents=True)
    for first_file, gif, scene in SCENES:
        for name in ("demo.md", "demo.tex", "paper.tex"):
            shutil.copy(Path("scripts") / name, WORKDIR / name)
        rec = Recorder(first_file)
        rec.pump(1.5)
        scene(rec)
        rec.save(OUT_DIR / gif)
        rec.quit()
    shutil.rmtree(WORKDIR, ignore_errors=True)


if __name__ == "__main__":
    main()
