Add-PodeRoute -Method Post -Path '/api/vms/:name/snapshots' -ScriptBlock {
    try {
        $name = $WebEvent.Parameters['name']
        $snap = Get-BodyValue $WebEvent.Data 'name'
        if (-not $snap) { Write-ErrorResponse "El nombre del snapshot es obligatorio" 400; return }
        New-VMSnapshot -Name $name -SnapName $snap `
            -Description (Get-BodyValue $WebEvent.Data 'description' '') `
            -Memory ([bool](Get-BodyValue $WebEvent.Data 'memory' $false)) `
            -Quiesce ([bool](Get-BodyValue $WebEvent.Data 'quiesce' $false))
        Write-Ok -Message "Snapshot '$snap' creado en $name"
    } catch { Write-ErrorResponse $_.Exception.Message 500 }
}

Add-PodeRoute -Method Delete -Path '/api/vms/:name/snapshots/:snap' -ScriptBlock {
    try {
        Remove-VMSnapshot -Name $WebEvent.Parameters['name'] -SnapName $WebEvent.Parameters['snap']
        Write-Ok -Message "Snapshot eliminado"
    } catch { Write-ErrorResponse $_.Exception.Message 500 }
}
