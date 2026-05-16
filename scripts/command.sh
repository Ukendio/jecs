$TYPES_FILE = "tools/analyze/Global_Types.d.luau"

if (-not (Test-Path $TYPES_FILE)) {
    Invoke-WebRequest `
        -Uri "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.lua" `
        -OutFile $TYPES_FILE
}

function lf {
    param([string]$Pattern)
    rg --files | rg $Pattern
}

function lsp {
    param([string[]]$Files = @("."))

    luau-lsp analyze `
        --sourcemap=sourcemap.json `
        --base-luaurc=.luaurc `
        --flag:LuauSolverV2=true `
        --definitions=$TYPES_FILE `
        @Files
}