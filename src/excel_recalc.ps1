# Open the workbook in Excel, recalculate the formulas, export the dashboard charts and the
# cohort grid as pictures for the README, and save.
$root = Split-Path -Parent $PSScriptRoot
$xlsx = Join-Path $root "excel\cohort_retention.xlsx"
$fig  = Join-Path $root "reports\figures"
New-Item -ItemType Directory -Force $fig | Out-Null

$names = @("02_retention_30_60_90.png", "03_retention_by_first_month.png",
           "04_retention_by_order_size.png", "05_buying_season.png")

$excel = New-Object -ComObject Excel.Application
$excel.Visible = $true          # range pictures only copy when Excel is visible
$excel.DisplayAlerts = $false
try {
    $wb = $excel.Workbooks.Open($xlsx)
    $excel.CalculateFull()

    # dashboard charts, in the order they were added
    $dash = $wb.Worksheets.Item("Dashboard")
    for ($i = 1; $i -le $dash.ChartObjects().Count; $i++) {
        $dash.ChartObjects($i).Chart.Export((Join-Path $fig $names[$i - 1])) | Out-Null
    }

    # the cohort grid itself, as a picture
    $ws = $wb.Worksheets.Item("Cohorts")
    $ws.Activate()
    $excel.ActiveWindow.DisplayGridlines = $false
    $rng = $ws.Range("A4:O29")
    $rng.CopyPicture(1, 2) | Out-Null
    $tmp = $ws.ChartObjects().Add(0, 0, $rng.Width, $rng.Height)
    $tmp.Activate()
    $tmp.Chart.Paste()
    $tmp.Chart.Export((Join-Path $fig "01_cohort_heatmap.png")) | Out-Null
    $tmp.Delete()

    $dash.Activate()
    $excel.ActiveWindow.DisplayGridlines = $false
    $dash.Range("A1").Select() | Out-Null
    $wb.Save()
    Write-Output ("avg month 1: " + $ws.Range("D29").Text + "   avg month 12: " + $ws.Range("O29").Text)
    Write-Output ("dashboard 90 days: " + $dash.Range("B7").Text)
    $wb.Close($false)
}
finally {
    $excel.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($excel) | Out-Null
}
