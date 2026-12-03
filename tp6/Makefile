IVL        = iverilog
VVP        = vvp
VIEWER     = gtkwave
YOSYS      = yosys
NETLISTSVG = netlistsvg

TOP_MODULE = top
IVLFLAGS   = -g2012 -Wall
IVLFLAGS  += -Isrc -Itb

BUILD_DIR     = build
TARGET        = arm_single
JSON_OUT      = $(BUILD_DIR)/$(TOP_MODULE).json
SVG_OUT       = $(BUILD_DIR)/$(TOP_MODULE).svg
DATAPATH_SVG  = $(BUILD_DIR)/datapath.svg
CTRL_SVG      = $(BUILD_DIR)/controller.svg

SRCS = $(wildcard src/*.sv)
TB   = tb/testbench.sv

all: $(BUILD_DIR)/$(TARGET).vvp

$(BUILD_DIR)/$(TARGET).vvp: $(SRCS) $(TB) | $(BUILD_DIR)
	$(IVL) $(IVLFLAGS) -o $@ $^

tb/memfile.dat: asm/generate_memfile.py
	python3 asm/generate_memfile.py

asm: tb/memfile.dat

sim: $(BUILD_DIR)/$(TARGET).vvp tb/memfile.dat
	@cp tb/memfile.dat $(BUILD_DIR)/
	cd $(BUILD_DIR) && $(VVP) $(TARGET).vvp

view: sim
	@echo "Abriendo GTKWave en segundo plano..."
	@$(VIEWER) $(BUILD_DIR)/ondas.vcd > /dev/null 2>&1 &

rtl: $(SRCS) | $(BUILD_DIR)
	@$(YOSYS) -p "verilog_defines -DSYNTHESIS=1; read_verilog -sv $(SRCS); hierarchy -top $(TOP_MODULE); proc; show -colors 2 -width -format dot -prefix $(BUILD_DIR)/rtl_schematic $(TOP_MODULE)" > /dev/null 2>&1
	@sed -i -E 's/\\n\$$paramod(&#9586;|\$$[a-f0-9]+&#9586;)([a-zA-Z0-9_]+)(&#9586;[^|]*)?/\\n\2/g' $(BUILD_DIR)/rtl_schematic.dot
	@echo "Abriendo visor interactivo xdot..."
	@xdot $(BUILD_DIR)/rtl_schematic.dot > /dev/null 2>&1 &

svg: $(SRCS) | $(BUILD_DIR)
	@echo "Generando diagramas esquematicos SVG (top, datapath, controller)..."
	@$(YOSYS) -p "verilog_defines -DSYNTHESIS=1; read_verilog -sv $(SRCS); hierarchy -top $(TOP_MODULE); proc; opt_clean; write_json $(JSON_OUT)" > /dev/null 2>&1
	@sed -i -E 's/"\$$paramod(\$$[a-zA-Z0-9]+)?\\\\([a-zA-Z0-9_]+)[^"]*"/"\2"/g' $(JSON_OUT)
	@$(NETLISTSVG) $(JSON_OUT) --skin skin.svg -o $(SVG_OUT)
	@$(YOSYS) -p "verilog_defines -DSYNTHESIS=1; read_verilog -sv $(SRCS); hierarchy -top datapath; proc; opt_clean; write_json $(BUILD_DIR)/datapath.json" > /dev/null 2>&1
	@sed -i -E 's/"\$$paramod(\$$[a-zA-Z0-9]+)?\\\\([a-zA-Z0-9_]+)[^"]*"/"\2"/g' $(BUILD_DIR)/datapath.json
	@$(NETLISTSVG) $(BUILD_DIR)/datapath.json --skin skin.svg -o $(DATAPATH_SVG)
	@$(YOSYS) -p "verilog_defines -DSYNTHESIS=1; read_verilog -sv $(SRCS); hierarchy -top controller; proc; opt_clean; write_json $(BUILD_DIR)/controller.json" > /dev/null 2>&1
	@sed -i -E 's/"\$$paramod(\$$[a-zA-Z0-9]+)?\\\\([a-zA-Z0-9_]+)[^"]*"/"\2"/g' $(BUILD_DIR)/controller.json
	@$(NETLISTSVG) $(BUILD_DIR)/controller.json --skin skin.svg -o $(CTRL_SVG)
	@echo "Diagramas generados:"
	@echo "  Top:        $(SVG_OUT)"
	@echo "  Datapath:   $(DATAPATH_SVG)"
	@echo "  Controller: $(CTRL_SVG)"

$(BUILD_DIR):
	mkdir -p $@

clean:
	rm -rf $(BUILD_DIR)

.PHONY: all asm sim view rtl svg clean
