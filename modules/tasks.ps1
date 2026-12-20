Add-PodeRoute -Method Get -Path '/api/tasks' -ScriptBlock {
    try { Write-Ok -Data @(Get-VMTasks) }
    catch { Write-ErrorResponse $_.Exception.Message 500 }
}
