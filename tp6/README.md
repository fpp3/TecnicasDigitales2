# TP6 — Procesador ARM Monociclo Ampliado (Técnicas Digitales II)

Este proyecto implementa y verifica las modificaciones pedidas sobre el procesador **ARMv4 monociclo** del capítulo 7 de *Digital Design and Computer Architecture — ARM Edition* (Harris & Harris), usando herramientas open-source (`iverilog`, `vvp`, `gtkwave`, `yosys` y `netlistsvg`).

---

## 1. ¿Qué se agregó respecto al procesador base?

1. **Instrucción `CMP`**: resta `SrcA - SrcB` y actualiza los 4 flags (`N, Z, C, V`), pero **no escribe** el resultado en ningún registro.
2. **Barrel Shifter**: permite aplicar desplazamientos y rotaciones (`LSL`, `LSR`, `ASR`, `ROR`) por un inmediato de 5 bits al segundo operando registro (`Rm`).
3. **Dos instrucciones nuevas** (tomadas de los Ejercicios 7.3 y 7.4 del libro):
   - **`TST`** (*Test Bits*): hace `SrcA & SrcB`, actualiza los flags `N` y `Z`, y **no escribe** en el banco de registros.
   - **`EOR`** (*Exclusive OR*): hace `SrcA ^ SrcB` y guarda el resultado en `Rd` (soportando inmediato o registro desplazado).
   - *(Extra)* También quedó implementada **`BIC`** (`SrcA & ~SrcB`) en la ALU y el decodificador.

---

## 2. Estructura de carpetas

```text
tp6/
├── Makefile                # Comandos para ensamblar, simular, ver ondas y generar SVGs
├── arm_cpu.gtkw            # Configuración guardada de señales para GTKWave
├── skin.svg                # Estilo visual para netlistsvg
├── sources/                # Archivos originales entregados por la cátedra (sin modificar)
├── src/                    # Código SystemVerilog modular del procesador ampliado
│   ├── top.sv              # Integra ARM + memoria de instrucciones (imem) + datos (dmem)
│   ├── arm.sv              # Conecta controller y datapath
│   ├── controller.sv       # Unidad de control (decode + condlogic)
│   ├── decode.sv           # Main Decoder, ALU Decoder y PC Logic
│   ├── condlogic.sv        # Registro de flags (CPSR) y evaluación de condición (condcheck)
│   ├── datapath.sv         # Camino de datos con el shifter integrado
│   ├── alu.sv              # ALU de 32 bits ampliada (ALUControl de 3 bits)
│   ├── shifter.sv          # Barrel shifter combinacional (LSL, LSR, ASR, ROR)
│   ├── building_blocks.sv  # mux2, flopr, flopenr, adder, regfile, extend
│   ├── imem.sv             # Memoria de instrucciones (carga memfile.dat)
│   └── dmem.sv             # Memoria de datos
├── asm/                    # Programa de prueba y herramientas de ensamblado/desensamblado
│   ├── test_program.s      # Código ensamblador comentado (40 instrucciones)
│   ├── generate_memfile.py # Ensamblador en Python -> genera tb/memfile.dat y tb/instr_filter.txt
│   └── arm_disasm_filter.py# Filtro dinámico (Translate Filter Process) para GTKWave
├── tb/                     # Banco de pruebas
│   ├── testbench.sv        # Testbench con reloj, reset, dump VCD y chequeo automático
│   ├── memfile.dat         # Código máquina en hexadecimal cargado por imem
│   └── instr_filter.txt    # Filtro estático de GTKWave para ver mnemónicos en Instr[31:0]
└── build/                  # Archivos generados (simulación, ondas.vcd y esquemáticos .svg)
```

---

## 3. Cambios realizados en el hardware

### A. Datapath y Barrel Shifter (`src/shifter.sv`, `src/datapath.sv`)
- Se creó el módulo `shifter` con las 4 operaciones comandadas por `sh = Instr[6:5]` y cantidad `shamt5 = Instr[11:7]`:
  - `2'b00`: `LSL` (`a << shamt5`)
  - `2'b01`: `LSR` (`a >> shamt5`)
  - `2'b10`: `ASR` (`{{32{a[31]}}, a} >> shamt5`, extiende signo)
  - `2'b11`: `ROR` (`{a, a} >> shamt5`, rotación circular a la derecha)
- En `datapath.sv`, el shifter se insertó a la salida `RD2` (`WriteData`) del `regfile` y antes de la entrada `0` del multiplexor `ALUSrc`.
- `WriteData` hacia `dmem` sale **antes** del shifter, por lo que `STR` sigue funcionando sin cambios.

### B. ALU de 3 bits (`src/alu.sv`)
Se amplió `ALUControl` de 2 a **3 bits** para sumar las operaciones lógicas nuevas:

| `ALUControl` | Operación | Instrucciones | Actualiza `C` y `V` |
| :---: | :---: | :--- | :---: |
| `3'b000` | `a + b` | `ADD`, `LDR`, `STR`, `B` | Sí (si `S=1`) |
| `3'b001` | `a - b` | `SUB`, `CMP` | Sí (si `S=1`) |
| `3'b010` | `a & b` | `AND`, `TST` | No |
| `3'b011` | `a \| b` | `ORR` | No |
| `3'b100` | `a ^ b` | `EOR` | No |
| `3'b101` | `a & ~b` | `BIC` | No |

### C. Unidad de Control (`src/decode.sv`, `src/condlogic.sv`)
- Se agregó la señal **`NoWrite`** en el **ALU Decoder** (`decode.sv`):
  - `CMP` (`Funct[4:1] = 4'b1010`): `ALUControl = 3'b001` (SUB), `NoWrite = 1`, `FlagW = 2'b11` (actualiza `N, Z, C, V`).
  - `TST` (`Funct[4:1] = 4'b1000`): `ALUControl = 3'b010` (AND), `NoWrite = 1`, `FlagW = 2'b10` (actualiza `N, Z`).
  - `EOR` (`Funct[4:1] = 4'b0001`): `ALUControl = 3'b100`, `NoWrite = 0`.
  - `BIC` (`Funct[4:1] = 4'b1110`): `ALUControl = 3'b101`, `NoWrite = 0`.
- En `condlogic.sv`, `NoWrite` bloquea la escritura en el banco de registros:
  ```systemverilog
  assign RegWrite = RegW & ~NoWrite & CondEx;
  ```
- En `decode.sv`, también se protege la lógica de salto por escritura a `R15`:
  ```systemverilog
  assign PCS = ((Rd == 4'b1111) & RegW & ~NoWrite) | Branch;
  ```

---

## 4. Programa de prueba (`asm/test_program.s`)

Es una extensión compacta (**40 instrucciones**) del programa original de Harris & Harris. Ejecuta:
1. **Pruebas base** (`SUB`, `ADD`, `ORR`, `AND`, `SUBS`, `BEQ`, `BGE`, `ADDLT`, `STR`, `LDR`, `ADD R15`, `B`) → escribe `7` en `mem[96]`.
2. **`CMP`** inmediato y por registro (`CMP R3, #5` y `CMP R2, R7`) junto con `BLE` y `BNE`. Además verifica `NoWrite`: como en `CMP` el campo `Rd` vale `0`, si fallara `NoWrite` pisaría `R0` y el `STR` final escribiría en una dirección incorrecta.
3. **Barrel Shifter**: encadena `LSL #1`, `LSR #1`, `ASR #1` (sobre `-8`) y `ROR #1` (sobre `9`, generando `0x80000004` con `N=1` verificado con `BPL`).
4. **`TST`**: prueba `Z=0` (`TST R6, #2` + `BEQ`) y `Z=1` (`TST R6, #8` + `BNE`), manteniendo `R0 = 0` (`NoWrite = 1`).
5. **`EOR`**: calcula `EOR R6, R6, #4` (`3 ^ 4 = 7`).
6. **Cierre**: `STR R6, [R0, #100]` escribe `7` en la dirección `100` (`0x64`). Si cualquier instrucción o salto condicional falla, el valor escrito no es `7` (o va a otra dirección) y el testbench marca error.

---

## 5. Cómo usarlo

Todos los comandos se corren desde la carpeta `TecnicasDigitales2/tp6/`:

```bash
# Re-ensamblar asm/generate_memfile.py -> actualiza tb/memfile.dat, tb/instr_filter.txt y asm/test_program.s
make asm

# Compilar con Icarus Verilog y correr la simulación
make sim

# Abrir las formas de onda en GTKWave
make view
# (Opcional: abrir directamente con la vista guardada de señales)
gtkwave build/ondas.vcd arm_cpu.gtkw &

# Generar diagramas esquemáticos RTL en SVG (build/top.svg, build/datapath.svg, build/controller.svg)
make svg

# Limpiar archivos generados en build/
make clean
```

### Salida esperada de `make sim`
```text
[PASS] Baseline memory write at address 96: Data = 7
[SUCCESS] Simulation succeeded! All tests passed (CMP, Shifter, TST, EOR).
          Written value 7 to address 100 (0x64).
```

> **Tip para GTKWave:** si cargan `Instr[31:0]` manualmente, pueden aplicar el filtro de texto `tb/instr_filter.txt` (*Clic derecho → Data Format → Translate Filter File → Enable and Select*) para ver las instrucciones en ensamblador en vez de en hexadecimal.
