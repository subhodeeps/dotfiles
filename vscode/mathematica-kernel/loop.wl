(* Runs the cells that kernel.py sends. kernel.py writes a cell to a file and then its number to the input.
   What a cell prints goes to the notebook as it is. Results are lines that start with a secret token. *)

SetOptions["stdout", FormatType -> OutputForm, PageWidth -> 120];

Begin["JupyterKernel`"];

cell = Environment["MATHEMATICA_CELL"];
token = Environment["MATHEMATICA_TOKEN"];

send[data_] := WriteString["stdout", "\n", token, BaseEncode[ExportByteArray[data, "RawJSON", "Compact" -> True]], "\n"];

pictures = _Graphics | _Graphics3D | _Image | _Image3D | _Graph | _GeoGraphics;
noFormula = _String | _Association | _Dataset | _InterpolatingFunction | _Function | _SparseArray | _ByteArray | _NumericArray;

text[x_] := With[{t = ToString[x, InputForm]},
  If[StringLength[t] > 100000, StringTake[t, 100000] <> " ... (shortened, it has " <> ToString[StringLength[t]] <> " characters)", t]];

(* TeXForm writes 1.5*10^-9 in a way that nothing can display, so repair it. *)
number = RegularExpression["\\\\text\\{(-?[0-9.]+)\\$\\\\grave\\{ \\}\\$\\*\\$\\{\\}\\^\\{\\\\wedge\\}\\$(-?[0-9]+)\\}"];
formula[x_] := "$\\displaystyle " <> StringReplace[ToString[TeXForm[x]],
  number :> ToString[ToExpression["$1"]] <> "\\times 10^{" <> "$2" <> "}"] <> "$";

show[x_] /; ! FreeQ[x, pictures] := With[{png = ExportByteArray[x, "PNG", ImageResolution -> 144]},
  If[ByteArrayQ[png], <|"text/plain" -> "-Graphics-", "image/png" -> BaseEncode[png]|>,
    <|"text/plain" -> "The picture could not be drawn."|>]];
show[x_] := With[{t = text[x]},
  If[StringLength[t] < 5000 && FreeQ[x, noFormula],
    <|"text/plain" -> t, "text/latex" -> formula[x]|>,
    <|"text/plain" -> t|>]];

(* Reads and runs one expression after the other, so that a line can use the package that the line before it loaded.
   % is the result of the line before, or of the cell before. %5 is the last result of cell 5. *)
run[n_] := Module[{file = OpenRead[cell, CharacterEncoding -> "UTF-8"], held, value, status = "ok"},
  $Line = n;
  While[status === "ok" && (held = Read[file, Hold[Expression]]) =!= EndOfFile,
    If[Head[held] =!= Hold,
      status = "syntax",
      value = CheckAbort[ReleaseHold[held], status = "aborted"; Null];
      Unprotect[Out]; Out[n] = value; Protect[Out];
      $Line = n + 1;
      If[value =!= Null, send[show[value]]]]];
  Close[file];
  send[<|"status" -> status|>]];

loop[] := While[True,
  CheckAbort[
    With[{line = InputString[""]},
      Which[
        line === EndOfFile, Exit[],
        StringMatchQ[line, DigitCharacter ..], run[FromDigits[line]]]],
    Null]];

End[];

JupyterKernel`loop[]
