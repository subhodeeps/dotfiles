"""Runs the cells of Jupyter notebooks (.ipynb) in Mathematica. loop.wl is the other half, inside Mathematica."""
import base64
import ctypes
import glob
import json
import os
import pty
import re
import secrets
import signal
import subprocess
import tempfile
import tty

from ipykernel.kernelapp import IPKernelApp
from ipykernel.kernelbase import Kernel


def newest_mathematica():
    found = glob.glob("/usr/local/Wolfram/*/*/Executables/WolframKernel")
    return max(found, key=lambda path: [int(n) for n in re.findall(r"\d+", path)])


class Mathematica(Kernel):
    implementation = banner = "Mathematica"
    implementation_version = "1.0"
    language_info = {"name": "wolfram", "mimetype": "application/vnd.wolfram.m", "file_extension": ".wl"}
    math = None

    def start_math(self):
        self.folder = tempfile.TemporaryDirectory(prefix="jupyter-mathematica-")    # only you can read it
        self.cell = os.path.join(self.folder.name, "cell.wl")
        self.token = secrets.token_hex(16)
        loop = os.path.join(os.path.dirname(os.path.abspath(__file__)), "loop.wl")

        # Mathematica can only be interrupted when it runs in a terminal, so give it one
        self.terminal, end = pty.openpty()
        tty.setraw(end)
        self.math = subprocess.Popen(
            [newest_mathematica(), "-noprompt"], stdin=end, stdout=end, stderr=end,
            env={**os.environ, "TERM": "xterm", "MATHEMATICA_TOKEN": self.token, "MATHEMATICA_CELL": self.cell},
            start_new_session=True,                                                 # an interrupt comes here first
            preexec_fn=lambda: ctypes.CDLL(None).prctl(1, signal.SIGKILL))          # Mathematica ends when this program ends
        os.close(end)
        self.received = bytearray()
        self.tell(f'Get["{loop}"]')

    def tell(self, line):
        os.write(self.terminal, (line + "\n").encode())

    def next_line(self):
        end = self.received.find(b"\n")
        while end < 0:
            start = len(self.received)
            try:
                self.received += os.read(self.terminal, 65536)
            except OSError:                                                         # Mathematica has ended
                return None
            end = self.received.find(b"\n", start)
        line = self.received[:end + 1].decode("utf-8", "replace")
        del self.received[:end + 1]
        return line

    def failed(self, name, text):
        error = {"ename": name, "evalue": text, "traceback": [f"{name}: {text}"]}
        self.send_response(self.iopub_socket, "error", error)
        return {"status": "error", "execution_count": self.execution_count, **error}

    def do_execute(self, code, silent, store_history=True, user_expressions=None, allow_stdin=False, **other):
        if self.math is None or self.math.poll() is not None:
            self.start_math()
        with open(self.cell, "w", encoding="utf-8") as f:
            f.write(code + "\n")
        self.tell(str(self.execution_count))

        empty = ""          # empty lines wait here, because one of them comes before each answer
        while True:
            try:
                line = self.next_line()
            except KeyboardInterrupt:
                self.math.send_signal(signal.SIGINT)
                self.tell("a")                                                      # "abort" in the menu that appears now
                continue
            if line is None:
                self.math.wait()
                return self.failed("Quit", "Mathematica has ended. The next cell starts it again, without your definitions.")
            if line.startswith(("\x1b[1G", "Interrupt> ")):                          # the echo of tell(), and that menu
                continue
            if line.startswith(self.token):
                answer = json.loads(base64.b64decode(line[len(self.token):]))
                empty = ""
                if "status" in answer:
                    break
                if not silent:
                    self.send_response(self.iopub_socket, "execute_result",
                                       {"execution_count": self.execution_count, "data": answer, "metadata": {}})
            elif line == "\n":
                empty += line
            elif not silent:
                self.send_response(self.iopub_socket, "stream", {"name": "stdout", "text": empty + line})
                empty = ""

        if answer["status"] == "syntax":
            return self.failed("Syntax error", "Mathematica can't read this cell. The cells after it did not run.")
        if answer["status"] == "aborted":
            return self.failed("Stopped", "You stopped this cell. Your definitions are still there.")
        return {"status": "ok", "execution_count": self.execution_count, "payload": [], "user_expressions": {}}

    def do_shutdown(self, restart):
        if self.math and self.math.poll() is None:
            os.close(self.terminal)
            try:
                self.math.wait(3)
            except subprocess.TimeoutExpired:
                self.math.kill()
        return {"status": "ok", "restart": restart}


if __name__ == "__main__":
    IPKernelApp.launch_instance(kernel_class=Mathematica)
