Add-PodeRoute -Method Post -Path '/api/vms/:name/power' -ScriptBlock {
    try {
        $name   = $WebEvent.Parameters['name']
        $action = $WebEvent.Data['action']
        $reason = [string]$WebEvent.Data['reason']
        if (-not $action) {
            Write-PodeJsonResponse -StatusCode 400 -Value @{ ok = $false; error = "Falta 'action'" }
            return
        }
        Invoke-PowerAction -Name $name -Action $action -Reason $reason
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; message = "VM $name : $action ejecutado" }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}