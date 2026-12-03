<#
.SYNOPSIS
  Ponte Antigravity -> Claude Code. Envia uma tarefa ao Claude em modo nao interativo
  (claude -p), na raiz do repositorio, e imprime a resposta no terminal.

.PARAMETER Prompt
  Texto da tarefa.
.PARAMETER PromptFile
  Arquivo .md/.txt com a tarefa (melhor para textos longos, com aspas ou acentos).
.PARAMETER Mode
  ask (padrao): so le o projeto e responde, sem alterar arquivos.
  edit: pode criar e editar arquivos do repositorio (nunca faz commit).
.PARAMETER Continue
  Continua a ultima conversa aberta por este script (session_id salvo em tools\.claude_session).
.PARAMETER Resume
  Continua uma conversa especifica pelo session_id.
.PARAMETER Model
  Modelo opcional, ex.: opus ou sonnet.
.PARAMETER ExtraAllowedTools
  Regras extras de permissao, ex.: "Bash(npm test *)".
.PARAMETER Json
  Imprime o JSON completo devolvido pelo Claude em vez de so o texto.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\ask_claude.ps1 -Prompt "Revise scripts/combat/combat.gd"
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\ask_claude.ps1 -Mode edit -PromptFile tarefa.md
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\ask_claude.ps1 -Continue -Prompt "Agora aplique a sugestao 2"
#>
[CmdletBinding()]
param(
    [string]$Prompt,
    [string]$PromptFile,
    [ValidateSet('ask', 'edit')][string]$Mode = 'ask',
    [switch]$Continue,
    [string]$Resume,
    [string]$Model,
    [string[]]$ExtraAllowedTools = @(),
    [switch]$Json
)

$ErrorActionPreference = 'Stop'

# UTF-8 na ida e na volta (acentos do pt-BR)
$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $utf8
$OutputEncoding = $utf8

$toolsDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $toolsDir
$sessionFile = Join-Path $toolsDir '.claude_session'
$systemFile = Join-Path $toolsDir 'claude_bridge_system.md'

$claude = Get-Command claude -ErrorAction SilentlyContinue
if (-not $claude) {
    [Console]::Error.WriteLine("[ask_claude] 'claude' nao esta no PATH. Instale com: irm https://claude.ai/install.ps1 | iex ; depois abra um terminal novo e rode 'claude' uma vez para fazer login.")
    exit 127
}

# Tarefa: -PromptFile, -Prompt ou stdin
if ($PromptFile) {
    $Prompt = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $PromptFile).Path, $utf8)
}
if ([string]::IsNullOrWhiteSpace($Prompt) -and [Console]::IsInputRedirected) {
    $Prompt = [Console]::In.ReadToEnd()
}
if ([string]::IsNullOrWhiteSpace($Prompt)) {
    [Console]::Error.WriteLine('[ask_claude] Nenhuma tarefa recebida. Use -Prompt, -PromptFile ou envie pelo stdin.')
    exit 2
}

$modeNote = if ($Mode -eq 'edit') {
    '[MODO: edit] Voce pode criar e editar arquivos deste repositorio. Nao faca commit.'
} else {
    '[MODO: ask] Apenas leia e responda. Nao altere nenhum arquivo.'
}
$fullPrompt = "$modeNote`n`n$Prompt"

# Permissoes: ask = somente leitura; edit = edicao de arquivos sem perguntar.
# Em -p, qualquer outra acao que precisaria de aprovacao e negada (ninguem responde ao prompt).
$gitRead = @('Bash(git status *)', 'Bash(git diff *)', 'Bash(git log *)')
$cliArgs = @('-p', '--output-format', 'json')
if (Test-Path -LiteralPath $systemFile) {
    $cliArgs += @('--append-system-prompt-file', $systemFile)
}
if ($Mode -eq 'edit') {
    $allowed = @('Read', 'Grep', 'Glob', 'Edit', 'Write') + $gitRead + $ExtraAllowedTools
    $cliArgs += @('--permission-mode', 'acceptEdits', '--allowedTools', ($allowed -join ','))
} else {
    $allowed = @('Read', 'Grep', 'Glob') + $gitRead + $ExtraAllowedTools
    $cliArgs += @('--permission-mode', 'dontAsk', '--allowedTools', ($allowed -join ','))
}

if ($Resume) {
    $cliArgs += @('--resume', $Resume)
} elseif ($Continue) {
    if (Test-Path -LiteralPath $sessionFile) {
        $cliArgs += @('--resume', (Get-Content -LiteralPath $sessionFile -Raw).Trim())
    } else {
        [Console]::Error.WriteLine('[ask_claude] Nenhuma sessao anterior salva; iniciando uma nova.')
    }
}
if ($Model) {
    $cliArgs += @('--model', $Model)
}

Set-Location -LiteralPath $repoRoot
$ErrorActionPreference = 'Continue'
$raw = $fullPrompt | & $claude.Source @cliArgs
$exitCode = $LASTEXITCODE
$text = (@($raw) -join "`n").Trim()

$res = $null
try { $res = $text | ConvertFrom-Json } catch { $res = $null }
if ($null -eq $res) {
    # Saida nao era JSON (erro antes de iniciar, por exemplo): repassa como veio
    Write-Output $text
    if ($exitCode -ne 0) { exit $exitCode } else { exit 1 }
}

if ($res.session_id) {
    Set-Content -LiteralPath $sessionFile -Value $res.session_id -Encoding ASCII
}
if ($Json) {
    Write-Output $text
} else {
    Write-Output $res.result
    $cost = ''
    if ($res.total_cost_usd) { $cost = ' | custo estimado US$ {0:N4}' -f [double]$res.total_cost_usd }
    [Console]::Error.WriteLine("[ask_claude] modo=$Mode session_id=$($res.session_id)$cost")
}

if ($exitCode -ne 0) { exit $exitCode }
if ($res.is_error) { exit 1 }
exit 0
