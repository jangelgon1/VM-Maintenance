Add-PodeRoute -Method Patch -Path '/api/vms/:name/resources' -ScriptBlock {
    try {
        $name = $WebEvent.Parameters['name']
        $cpu  = Get-BodyValue $WebEvent.Data 'numCpu'
        $mem  = Get-BodyValue $WebEvent.Data 'memoryGB'
        if (-not $cpu -and -not $mem) {
            Write-ErrorResponse "Debe indicar numCpu o memoryGB" 400; return
        }
        Set-VMResources -Name $name `
            -NumCpu ($(if ($cpu) { [int]$cpu } else { $null })) `
            -MemoryGB ($(if ($mem) { [int]$mem } else { $null }))
        Write-Ok -Message "Recursos actualizados en $name"
    } catch { Write-ErrorResponse $_.Exception.Message 500 }
}
