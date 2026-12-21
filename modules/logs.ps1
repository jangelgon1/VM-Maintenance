Add-PodeRoute -Method Get -Path '/api/vms/:name/logs' -ScriptBlock {
    try {
        $lines = 50
        if ($WebEvent.Query['lines']) { $lines = [int]$WebEvent.Query['lines'] }
        $data = Get-VMLogs -Name $WebEvent.Parameters['name'] -Lines $lines
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; data = @($data) }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}