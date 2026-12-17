# UTF-8 everywhere: Russian text and tool output stay readable.
[Console]::InputEncoding = [Console]::OutputEncoding = $OutputEncoding = [System.Text.UTF8Encoding]::new( $false )

# AI agents and scripts get a plain, fast shell without prompt and key bindings.
if( $env:CLAUDECODE -or [Console]::IsOutputRedirected -or [Console]::IsInputRedirected ) { return }

Set-PSReadLineOption -PredictionSource History -PredictionViewStyle ListView -HistoryNoDuplicates -BellStyle None
Set-PSReadLineOption -Colors @{ Command = '#89B4FA'; Parameter = '#A6ADC8'; String = '#A6E3A1'; InlinePrediction = '#6C7086'; ListPredictionSelected = "`e[48;2;49;50;68m" }
Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
Set-PSReadLineKeyHandler -Key Ctrl+d -Function DeleteCharOrExit

if( Get-Command -Name starship -ErrorAction Ignore ) {
  Invoke-Expression ( & starship init powershell )
}
