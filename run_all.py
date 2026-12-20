"""Run the whole project: SQL, then the Excel workbook, then Excel itself to calculate the
formulas and export the chart pictures. Takes about 30 seconds.

    py run_all.py

The last step (src/excel_recalc.ps1) needs Excel on Windows. Without it the workbook still
works; the formulas calculate when it is opened, but reports/figures/ is not refreshed.
"""
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def step(args):
    print(f"\n> {' '.join(args)}")
    subprocess.run(args, cwd=ROOT, check=True)


step([sys.executable, "src/run_sql.py"])
step([sys.executable, "src/build_excel.py"])
if shutil.which("powershell"):
    try:
        step(["powershell", "-ExecutionPolicy", "Bypass", "-File", "src/excel_recalc.ps1"])
    except subprocess.CalledProcessError:
        print("Excel step skipped (Excel not available). Formulas will calculate when the file is opened.")
