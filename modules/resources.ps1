Add-PodeRoute -Method Patch -Path '/api/vms/:name/resources' -ScriptBlock {
    try {
        $name   = $WebEvent.Parameters['name']
        $cpu    = $WebEvent.Data['numCpu']
        $mem    = $WebEvent.Data['memoryGB']
        $reason = [string]$WebEvent.Data['reason']
        if (-not $cpu -and -not $mem) {
            Write-PodeJsonResponse -StatusCode 400 -Value @{ ok = $false; error = "Indica numCpu o memoryGB" }
            return
        }
        Set-VMResources -Name $name -NumCpu $cpu -MemoryGB $mem -Reason $reason
        Write-PodeJsonResponse -StatusCode 200 -Value @{ ok = $true; message = "Recursos actualizados en $name" }
    } catch {
        Write-PodeJsonResponse -StatusCode 500 -Value @{ ok = $false; error = $_.Exception.Message }
    }
}