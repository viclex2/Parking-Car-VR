# Lee la palanca del Arduino por USB y se la pasa al juego dentro de este mismo PC (127.0.0.1, puerto 47811).
# No sale nada a internet ni a la red de casa.
$udp = New-Object System.Net.Sockets.UdpClient
$udp.Connect('127.0.0.1', 47811)
Write-Host 'Puente de la palanca. Deja esta ventana abierta mientras juegas; ciérrala para parar.'
while ($true) {
  $ok = $false
  foreach ($nombre in ([System.IO.Ports.SerialPort]::GetPortNames() | Sort-Object -Unique)) {
    $p = New-Object System.IO.Ports.SerialPort $nombre, 115200
    $p.ReadTimeout = 2500; $p.NewLine = "`n"; $p.DtrEnable = $true
    try {
      $p.Open()
      $fin = (Get-Date).AddSeconds(5); $es = $false
      while (-not $es -and (Get-Date) -lt $fin) { if ($p.ReadLine().Trim() -match '^P \d+ \d+ [01]$') { $es = $true } }
      if ($es) {
        Write-Host "Palanca encontrada en $nombre"; $ok = $true
        while ($true) {
          $l = $p.ReadLine().Trim()
          if ($l -match '^P \d+ \d+ [01]$') { $b = [Text.Encoding]::ASCII.GetBytes($l); try { [void]$udp.Send($b, $b.Length) } catch { } }
        }
      }
    } catch { if ($ok) { Write-Host 'Se ha desconectado la palanca.' } }
    finally { if ($p.IsOpen) { $p.Close() }; $p.Dispose() }
  }
  if (-not $ok) { Write-Host 'No veo la palanca. ¿Está enchufada, con el programa subido y el IDE cerrado? Lo intento otra vez…' }
  Start-Sleep -Seconds 3
}
