-- Alt+J (bindings.json): show the line of the cursor in the PDF, in a bookokrat that has it open
local micro = import("micro")
local shell = import("micro/shell")

function forward(bp)
    local source = bp.Buf.AbsPath
    local pdf, found = source:gsub("%.tex$", ".pdf")
    if found == 0 then
        micro.InfoBar():Error("Not a .tex file")
        return
    end
    local place = (bp.Cursor.Y + 1) .. ":" .. (bp.Cursor.X + 1) .. ":" .. source
    local output, err = shell.ExecCommand("bookokrat", "--synctex-forward", place, pdf)
    if err ~= nil then
        micro.InfoBar():Error("bookokrat: " .. output)
    end
end
