Add-PodeRoute -Method Post -Path '/api/vms/:name/snapshots/:snap/restore' -ScriptBlock {
    try {
        Restore-VMSnapshot -Name $WebEvent.Parameters['name'] -SnapName $WebEvent.Parameters['snap']
        Write-Ok -Message "VM restaurada al snapshot"
    } catch { Write-ErrorResponse $_.Exception.Message 500 }
}
