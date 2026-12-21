Add-PodeRoute -Method Get -Path '/api/tasks' -ScriptBlock {
    try {
        $data = Get-VMTasks
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; data = @($data) }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}