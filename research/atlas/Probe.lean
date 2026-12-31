/-
Asks Lean about declarations in a compiled file, from outside that file.

  lean --run Probe.lean <nonce> <dir> <Module> <name>...

`replay.ts` compiles a cited file to `<dir>/<Module>.olean` and runs this
program on the result. It imports only `Lean`. Nothing the cited file
defines, prints or rebinds runs here, so the file cannot answer for the
checker. An earlier replay appended `#print axioms` to the file itself, and
a file could redefine that command (2026-12-31).

One line per name: its kind, whether this module declares it, and every
axiom it rests on. Each axiom is printed with the module that declares it,
as `name@Module`, because a file can declare an axiom of its own called
`propext` (a second judge did, 2026-12-31). `missing.<name>` means a
constant the proof uses was not found.
-/
import Lean
open Lean

def kindOf : ConstantInfo → String
  | .thmInfo _ => "theorem"
  | .defnInfo v => if v.safety == .safe then "def" else "unsafe-def"
  | .axiomInfo _ => "axiom"
  | .opaqueInfo _ => "opaque"
  | .inductInfo v => if v.isUnsafe then "unsafe-inductive" else "inductive"
  | .ctorInfo _ => "constructor"
  | .recInfo _ => "recursor"
  | .quotInfo _ => "quot"

/-- Walks every constant `c` uses. The state is the constants seen and the axioms found. -/
partial def axiomsOf (env : Environment) (c : Name) : StateM (NameSet × NameSet) Unit := do
  if (← get).1.contains c then return
  modify fun (seen, ax) => (seen.insert c, ax)
  let used (e : Expr) : StateM (NameSet × NameSet) Unit := e.getUsedConstants.forM (axiomsOf env)
  match env.find? c with
  | some (.axiomInfo v) => modify (fun (seen, ax) => (seen, ax.insert c)); used v.type
  | some (.defnInfo v) => used v.type; used v.value
  | some (.thmInfo v) => used v.type; used v.value
  | some (.opaqueInfo v) => used v.type; used v.value
  | some (.ctorInfo v) => used v.type
  | some (.recInfo v) => used v.type
  | some (.inductInfo v) => used v.type; v.ctors.forM (axiomsOf env)
  | some (.quotInfo _) => pure ()
  | none => modify fun (seen, ax) => (seen, ax.insert (`missing ++ c))

unsafe def main (args : List String) : IO UInt32 := do
  match args with
  | nonce :: dir :: mod :: names =>
    let (data, _) ← readModuleData (System.FilePath.mk dir / s!"{mod}.olean")
    -- A `module` file keeps proof bodies in a second file this program does not read.
    if data.isModule then
      IO.println s!"ATLAS {nonce} MODULE-SYSTEM"
      return 0
    initSearchPath (← findSysroot) [dir]
    let env ← importModules #[{ module := mod.toName }] {} (loadExts := false)
    for n in names do
      let name := n.toName
      match env.find? name with
      | none => IO.println s!"ATLAS {nonce} {n} absent"
      | some ci =>
        let here := data.constNames.contains name
        let ((), (_, ax)) := (axiomsOf env name).run ({}, {})
        let home (a : Name) : String :=
          match env.getModuleIdxFor? a with
          | some i => toString env.header.moduleNames[i.toNat]!
          | none => "nowhere"
        let axs := ", ".intercalate (ax.toList.map fun a => s!"{a}@{home a}")
        IO.println s!"ATLAS {nonce} {n} kind={kindOf ci} here={here} axioms=[{axs}]"
    IO.println s!"ATLAS {nonce} DONE"
    return 0
  | _ =>
    IO.eprintln "usage: lean --run Probe.lean <nonce> <dir> <Module> <name>..."
    return 2
