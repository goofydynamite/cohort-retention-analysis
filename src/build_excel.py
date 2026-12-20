"""Build excel/cohort_retention.xlsx from the CSVs in outputs/."""
from pathlib import Path

import pandas as pd
from openpyxl import Workbook
from openpyxl.chart import BarChart, LineChart, Reference
from openpyxl.formatting.rule import ColorScaleRule
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.table import Table, TableStyleInfo

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "outputs"
XLSX = ROOT / "excel" / "cohort_retention.xlsx"

BOLD = Font(bold=True)
GREY = PatternFill("solid", fgColor="D9D9D9")
THIN = Side(style="thin", color="A6A6A6")
BOX = Border(left=THIN, right=THIN, top=THIN, bottom=THIN)
PCT = "0.0%"


def csv(name):
    return pd.read_csv(OUT / f"{name}.csv", dtype={"cohort_month": str, "month_of_year": str})


def blues(ws, rng):
    # Excel's built-in "White - Blue" style scale
    ws.conditional_formatting.add(rng, ColorScaleRule(start_type="min", start_color="FCFCFF",
                                                      end_type="max", end_color="5A8AC6"))


def red_green(ws, rng):
    # Excel's built-in "Red - White - Green" style scale, white at zero
    ws.conditional_formatting.add(rng, ColorScaleRule(
        start_type="min", start_color="F8696B", mid_type="num", mid_value=0, mid_color="FFFFFF",
        end_type="max", end_color="63BE7B"))


def widen(ws, col_letter, width):
    ws.column_dimensions[col_letter].width = max(ws.column_dimensions[col_letter].width or 0, width)


def add_table(ws, df, name, top=1, left=1, pct=(), num=()):
    """Write df as an Excel table (Insert > Table) starting at top/left."""
    for j, col in enumerate(df.columns):
        ws.cell(row=top, column=left + j, value=col)
    for i, row in enumerate(df.itertuples(index=False), start=top + 1):
        for j, (col, v) in enumerate(zip(df.columns, row)):
            if pd.isna(v):
                continue
            cell = ws.cell(row=i, column=left + j, value=v / 100 if col in pct else v)
            if col in pct:
                cell.number_format = PCT
            elif col in num:
                cell.number_format = "#,##0"
    ref = f"{get_column_letter(left)}{top}:{get_column_letter(left + len(df.columns) - 1)}{top + len(df)}"
    t = Table(displayName=name, ref=ref)
    t.tableStyleInfo = TableStyleInfo(name="TableStyleMedium2", showRowStripes=True)
    ws.add_table(t)
    # leave room for the header text plus the filter button
    for j, col in enumerate(df.columns):
        widen(ws, get_column_letter(left + j), len(col) + 5)
    return top + len(df)


def monthly_grid(wb):
    ws = wb.active
    ws.title = "Cohorts"
    g = csv("cohort_grid_wide")
    ws["A1"] = "Monthly retention by cohort"
    ws["A1"].font = Font(bold=True, size=13)
    ws["A2"] = "Dec 2009 = customers already trading before the data starts. Not in the average."

    top = 4
    heads = ["Cohort", "Customers"] + [f"M{i}" for i in range(13)]
    for j, h in enumerate(heads, start=1):
        c = ws.cell(row=top, column=j, value=h)
        c.font, c.fill, c.border = BOLD, GREY, BOX
        c.alignment = Alignment(horizontal="center")
    for i, row in enumerate(g.itertuples(index=False), start=top + 1):
        ws.cell(row=i, column=1, value=row.cohort_month).border = BOX
        c = ws.cell(row=i, column=2, value=int(row.cohort_size))
        c.number_format, c.border = "#,##0", BOX
        for m in range(13):
            c = ws.cell(row=i, column=3 + m)
            c.border = BOX
            v = getattr(row, f"m{m}")
            if not pd.isna(v):
                c.value, c.number_format = v / 100, PCT
    last = top + len(g)

    # average of the new-customer cohorts only (Jan 2010 on = second data row onwards)
    first_new = top + 2
    avg = last + 1
    ws.cell(row=avg, column=1, value="Average").font = BOLD
    for m in range(13):
        col = get_column_letter(3 + m)
        rng, n = f"{col}{first_new}:{col}{last}", f"$B${first_new}:$B${last}"
        c = ws.cell(row=avg, column=3 + m,
                    value=f'=SUMPRODUCT({n},{rng})/SUMPRODUCT({n},--({rng}<>""))')
        c.number_format, c.font = PCT, BOLD
    for j in range(1, 16):
        ws.cell(row=avg, column=j).border = Border(top=Side(style="medium"), bottom=THIN,
                                                   left=THIN, right=THIN)
    ws.cell(row=top + 1, column=1).font = Font(italic=True)

    blues(ws, f"D{top + 1}:O{last}")   # M0 is always 100% so it's left out of the scale
    ws.column_dimensions["A"].width = 10
    ws.column_dimensions["B"].width = 11
    for m in range(13):
        ws.column_dimensions[get_column_letter(3 + m)].width = 7.5
    ws.freeze_panes = ws.cell(row=top + 1, column=3)


def retention(wb):
    ws = wb.create_sheet("30-60-90")
    r = csv("retention_30_60_90")
    rank = csv("cohort_ranking")[["cohort_month", "rank_90d", "diff_vs_avg_pts"]]
    r = r.merge(rank, on="cohort_month", how="left")
    df = pd.DataFrame({
        "Cohort": r.cohort_month,
        "Customers": r.cohort_size,
        "30 days": r.retained_30d_pct,
        "60 days": r.retained_60d_pct,
        "90 days": r.retained_90d_pct,
        "Rank": r.rank_90d,
        "vs avg": r.diff_vs_avg_pts,
    })
    last = add_table(ws, df, "Retention", pct=("30 days", "60 days", "90 days", "vs avg"),
                     num=("Customers",))
    for i in range(2, last + 1):
        ws.cell(row=i, column=7).number_format = "+0.0%;-0.0%;0.0%"
    for col in "CDE":
        blues(ws, f"{col}2:{col}{last}")
    red_green(ws, f"G2:G{last}")

    avg = last + 2
    ws.cell(row=avg, column=1, value="Average").font = BOLD
    for col in "CDE":
        rng, n = f"{col}2:{col}{last}", f"$B$2:$B${last}"
        c = ws[f"{col}{avg}"]
        c.value = f'=SUMPRODUCT({n},{rng})/SUMPRODUCT({n},--({rng}<>""))'
        c.number_format, c.font = PCT, BOLD

    gaps = csv("days_to_return_distribution")
    gdf = pd.DataFrame({
        "Days to come back": gaps.gap_band.str[4:],
        "Customers": gaps.customers,
        "% of returners": gaps.pct_of_returners,
        "Cumulative": gaps.cumulative_pct,
    })
    add_table(ws, gdf, "DaysToReturn", left=9, pct=("% of returners", "Cumulative"), num=("Customers",))

    for col, w in zip("ABCDEFG", [10, 13, 10, 10, 10, 9, 10]):
        widen(ws, col, w)
    widen(ws, "I", 20)
    ws.freeze_panes = "A2"


def drivers(wb):
    ws = wb.create_sheet("Drivers")
    row = 1

    s = csv("return_by_acquisition_season")
    names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    df = pd.DataFrame({"First bought in": [names[int(m) - 1] for m in s.month_of_year],
                       "2010": s.retained_90d_2010, "2011": s.retained_90d_2011})
    last = add_table(ws, df, "Season", top=row, pct=("2010", "2011"))
    blues(ws, f"B{row + 1}:C{last}")
    row = last + 3

    v = csv("return_by_first_order_value")
    df = pd.DataFrame({"First order": [f"£{a:,.0f} - £{b:,.0f}" for a, b in zip(v.from_gbp, v.to_gbp)],
                       "Customers": v.customers, "Came back": v.back_90, "90 day %": v.retained_90d_pct})
    last = add_table(ws, df, "OrderValue", top=row, pct=("90 day %",), num=("Customers", "Came back"))
    blues(ws, f"D{row + 1}:D{last}")
    row = last + 3

    c = csv("return_by_country")
    df = pd.DataFrame({"Country": c.country, "Customers": c.customers, "Came back": c.back_90,
                       "90 day %": c.retained_90d_pct})
    last = add_table(ws, df, "Country", top=row, pct=("90 day %",), num=("Customers", "Came back"))
    blues(ws, f"D{row + 1}:D{last}")

    p = csv("cohort_profile")
    df = pd.DataFrame({
        "Cohort": p.cohort_month, "Customers": p.customers, "90 day %": p.retained_90d_pct,
        "Returned Sep-Nov": p.pct_return_sep_nov, "Avg first order £": p.avg_first_order_gbp,
        "Avg products": p.avg_first_products, "UK %": p.pct_uk,
    })
    last = add_table(ws, df, "CohortProfile", left=7, pct=("90 day %", "Returned Sep-Nov", "UK %"),
                     num=("Customers", "Avg first order £", "Avg products"))
    blues(ws, f"I2:I{last}")
    blues(ws, f"J2:J{last}")

    a = csv("active_customers_by_calendar_month")
    df = pd.DataFrame({"Month": a.order_month, "Returning customers": a.returning_customers,
                       "New customers": a.new_customers, "Index": a.returning_index})
    last = add_table(ws, df, "BuyingSeason", left=15, num=("Returning customers", "New customers", "Index"))
    blues(ws, f"P2:P{last}")

    widen(ws, "A", 18)
    widen(ws, "G", 10)
    widen(ws, "O", 10)


def grid_data(wb):
    ws = wb.create_sheet("Data")
    g = csv("cohort_grid_long")
    df = pd.DataFrame({"Cohort": g.cohort_month, "Cohort size": g.cohort_size,
                       "Month": g.month_number, "Active": g.active_customers, "Active %": g.active_pct})
    add_table(ws, df, "GridData", pct=("Active %",), num=("Cohort size", "Active"))
    ws.freeze_panes = "A2"


def chart_style(chart, title, y_fmt=None, width=16, height=7.5):
    chart.title = title
    chart.title.overlay = False
    chart.width, chart.height = width, height
    chart.legend.position = "r"
    chart.legend.overlay = False
    # openpyxl hides axes unless told not to
    chart.x_axis.delete = False
    chart.y_axis.delete = False
    if y_fmt:
        chart.y_axis.numFmt = y_fmt
    return chart


def dashboard(wb):
    ws = wb.create_sheet("Dashboard", 0)
    r = wb["30-60-90"]
    d = wb["Drivers"]

    ws["A1"] = "Cohort retention summary"
    ws["A1"].font = Font(bold=True, size=13)
    ws["A2"] = "Jan 2010 - Aug 2011 cohorts"
    # rows 2-21 of the 30-60-90 sheet are the Jan 2010 - Aug 2011 cohorts (full 90 days)
    rows = [
        ("New customers", "=SUM('30-60-90'!B2:B21)", "#,##0"),
        ("Back within 30 days", "=SUMPRODUCT('30-60-90'!$B$2:$B$21,'30-60-90'!C2:C21)/SUM('30-60-90'!$B$2:$B$21)", PCT),
        ("Back within 60 days", "=SUMPRODUCT('30-60-90'!$B$2:$B$21,'30-60-90'!D2:D21)/SUM('30-60-90'!$B$2:$B$21)", PCT),
        ("Back within 90 days", "=SUMPRODUCT('30-60-90'!$B$2:$B$21,'30-60-90'!E2:E21)/SUM('30-60-90'!$B$2:$B$21)", PCT),
        ("Best cohort (90 days)", "Jul 2011", None),
        ("Worst cohort (90 days)", "Dec 2010", None),
    ]
    for i, (label, value, fmt) in enumerate(rows, start=4):
        a, b = ws.cell(row=i, column=1, value=label), ws.cell(row=i, column=2, value=value)
        a.border = b.border = BOX
        b.font = BOLD
        b.alignment = Alignment(horizontal="right")
        if fmt:
            b.number_format = fmt
    ws.column_dimensions["A"].width = 24
    ws.column_dimensions["B"].width = 12

    c1 = chart_style(LineChart(), "Back within 30 / 60 / 90 days, by cohort", "0%")
    c1.add_data(Reference(r, min_col=3, max_col=5, min_row=1, max_row=21), titles_from_data=True)
    c1.set_categories(Reference(r, min_col=1, min_row=2, max_row=21))
    ws.add_chart(c1, "D2")

    c2 = chart_style(BarChart(), "90-day retention by month of first purchase", "0%")
    c2.type, c2.grouping = "col", "clustered"
    c2.add_data(Reference(d, min_col=2, max_col=3, min_row=1, max_row=13), titles_from_data=True)
    c2.set_categories(Reference(d, min_col=1, min_row=2, max_row=13))
    ws.add_chart(c2, "M2")

    c3 = chart_style(BarChart(), "90-day retention by first order size", "0%")
    c3.type = "col"
    c3.add_data(Reference(d, min_col=4, min_row=16, max_row=20), titles_from_data=True)
    c3.set_categories(Reference(d, min_col=1, min_row=17, max_row=20))
    c3.legend = None
    ws.add_chart(c3, "D18")

    c4 = chart_style(LineChart(), "Existing customers buying each month", "#,##0")
    c4.add_data(Reference(d, min_col=16, min_row=1, max_row=24), titles_from_data=True)
    c4.set_categories(Reference(d, min_col=15, min_row=2, max_row=24))
    c4.legend = None
    ws.add_chart(c4, "M18")

    # straight lines and one colour per series, like Excel's own defaults
    for c in (c1, c2, c3, c4):
        c.varyColors = False
    for c in (c1, c4):
        for series in c.series:
            series.smooth = False


if __name__ == "__main__":
    XLSX.parent.mkdir(exist_ok=True)
    wb = Workbook()
    monthly_grid(wb)
    retention(wb)
    drivers(wb)
    grid_data(wb)
    dashboard(wb)
    wb.properties.creator = "Deepti Singh Kushwaha"
    wb.properties.lastModifiedBy = "Deepti Singh Kushwaha"
    wb.save(XLSX)
    print(f"saved {XLSX.relative_to(ROOT)}")
