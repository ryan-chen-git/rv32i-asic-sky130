from pathlib import Path
import re
import shutil
import tempfile
from hammer.vlsi import HammerTool

ROOT = Path(__file__).resolve().parent.parent


def snapshot_layout_lefs(tool: HammerTool) -> bool:
    """Keep saved databases independent of Hammer's mutable technology cache."""
    cache = Path(tool.technology.cache_dir).resolve()
    for link in Path(tool.run_dir).glob('*/libs/lef/*'):
        if not link.is_symlink() or not link.resolve().is_relative_to(cache):
            continue
        # Replace only the saved database's link, never the shared library.
        # Preserve timestamps as well as contents for Innovus integrity checks.
        with tempfile.NamedTemporaryFile(dir=link.parent, prefix='.lef-', delete=False) as f:
            snapshot = Path(f.name)
        try:
            shutil.copy2(link, snapshot)
            snapshot.replace(link)
        finally:
            snapshot.unlink(missing_ok=True)
    return True


def prepare_sim_models(tool: HammerTool) -> bool:
    # Hammer removes simv before compiling but leaves VCS's incremental stamp.
    # Remove that generated stamp too, so an unchanged rerun recreates simv.
    (Path(tool.run_dir) / 'simv.daidir/.vcs.timestamp').unlink(missing_ok=True)
    # VCS rejects the installed HVL UDP port declarations under nettype none.
    # Patch only a local copy's nettype directives; preserve all UDP tables.
    source = Path(tool.get_setting('technology.sky130.sky130A')) / 'libs.ref/sky130_fd_sc_hvl/verilog/primitives.v'
    if str(source) not in tool.input_files:
        return True
    local = Path(tool.run_dir) / 'sky130_hvl_primitives.v'
    local.write_text(source.read_text().replace('`default_nettype none', '`default_nettype wire'))
    tool.input_files = [str(local) if name == str(source) else name for name in tool.input_files]
    return True


def check_sim_result(tool: HammerTool) -> bool:
    # The installed VCS plugin does not propagate a runtime $fatal to Hammer.
    if not tool.get_setting('sim.inputs.execute_sim'):
        return True
    log = Path(tool.run_dir) / 'sim.log'
    if not log.is_file():
        tool.logger.error('Missing simulation log: expected sim.log in the run directory')
        return False
    if re.search(r'^(?:Fatal:|Error:)', log.read_text(), re.MULTILINE):
        tool.logger.error('Testbench failed; see ' + str(log))
        return False
    return True


def prepare_views(tool: HammerTool) -> bool:
    """Equivalent of the reference LEF fixes, in this run's technology cache."""
    pdk = Path(tool.get_setting('technology.sky130.sky130A'))
    extra = Path(tool.get_setting('technology.sky130.misc_tapeout_collateral'))
    cache = Path(tool.technology.cache_dir)
    src = (pdk / 'libs.ref/sky130_fd_io/lef/sky130_ef_io.lef').read_text()
    def macro_fix(match):
        macro = match.group(0)
        # Merge repeated PIN declarations rather than silently losing geometry.
        seen = {}
        def collect(pin):
            name, body = pin.group(1), pin.group(2)
            if name in seen:
                seen[name] += re.findall(r'    PORT\n.*?    END\n', body, re.S)
                return ''
            seen[name] = []
            return pin.group(0)
        macro = re.sub(r'  PIN (\S+)\n(.*?)  END \1\n', collect, macro, flags=re.S)
        for name, ports in seen.items():
            macro = macro.replace(f'  END {name}\n', ''.join(ports)+f'  END {name}\n')
        if 'CLASS PAD POWER ;' in macro:
            def core_port(pin):
                if pin.group(1) not in {'VCCD','VCCD1','VSSD','VSSD1','VDDA','VSSA','VDDIO','VSSIO'}:
                    return pin.group(0)
                return re.sub(r'(    PORT\n)(.*?)(    END\n)',
                    lambda p: p[1]+('      CLASS CORE ;\n' if 'LAYER met3' in p[2] else '')+p[2]+p[3],
                    pin.group(0), flags=re.S)
            macro = re.sub(r'  PIN (\S+)\n(.*?)  END \1\n', core_port, macro, flags=re.S)
        if re.match(r'MACRO sky130_ef_io__(connect_|disconnect_)', macro):
            macro = macro.replace('CLASS PAD AREAIO', 'CLASS PAD SPACER')
        macro = macro.replace('  PIN OUT\n    DIRECTION INPUT ;',
                              '  PIN OUT\n    DIRECTION INPUT ;\n    ANTENNAGATEAREA 1.529 LAYER met3 ;')
        return macro
    src = re.sub(r'MACRO (\S+)\n.*?END \1\n', macro_fix, src, flags=re.S)
    (cache/'sky130_ef_io.lef').write_text(src)
    ls = (extra/'OPEN-PDKS-Modifications/sky130_fd_sc_hvl__lsbufhv2lv_1_m1_access/sky130_fd_sc_hvl__lsbufhv2lv_1.lef').read_text()
    ls = re.sub(r'^\s*SITE \S+ ;\s*$', '', ls, flags=re.M).replace('CLASS CORE ;','CLASS BLOCK ;')
    dest = cache/'fd_sc_hvl__lef/sky130_fd_sc_hvl__lsbufhv2lv_1.lef'
    dest.parent.mkdir(exist_ok=True)
    dest.write_text(ls)
    # Installed _nointpwr derivatives have malformed comments at FF. Use the
    # matching original Liberty, retaining its actual internal-power tables.
    for lib in tool.technology.config.libraries:
        path = lib.nldm_liberty_file
        if path and path.endswith('_nointpwr.lib'):
            original = Path(path.replace('_nointpwr.lib','.lib'))
            if not original.is_file():
                raise FileNotFoundError(original)
            lib.nldm_liberty_file = str(original)
    if tool.tool_config_prefix() == "synthesis.genus":
        tool.append("set_db hdl_error_on_blackbox false")
    return True


def preserve_pads(tool: HammerTool) -> bool:
    tool.append('set_dont_touch [get_db insts -if {.base_cell.name == sky130_ef_io__* || .base_cell.name == sky130_fd_io__top_xres4v2 || .base_cell.name == sky130_fd_sc_hvl__lsbufhv2lv_1 || .base_cell.name == simple_por}] true')
    tool.append('set_dont_touch [get_nets -hierarchical {*amux* *porb_h *tie_hi* *tie_lo* *reset_hi *reset_lo}] true')
    return True


def floorplan(tool: HammerTool) -> bool:
    tool.append(f'source {{{ROOT / "io/floorplan.tcl"}}}')
    return True


def rails(tool: HammerTool) -> bool:
    # Tcl procedures are not restored with a database when resuming here.
    tool.append(f'source {{{ROOT / "io/power.tcl"}}}')
    # Preserve any preliminary standard-cell placement, as in upstream.
    tool.append('set pg_placed_stdcells [get_db insts -if {.is_macro == false && .place_status == placed}]')
    tool.append('set_db $pg_placed_stdcells .place_status unplaced')
    # The relocated LS has M1 supply collectors just outside its LEF boundary.
    # Reserve that access area while building core rails, then remove the
    # temporary blockage before routing those collectors.
    tool.append('lassign [lindex [get_db [get_db insts frame/reset_level_shifter] .bbox] 0] lx ly ux uy')
    tool.append('create_route_blockage -name reset_ls_rail_keepout -layers met1 -pg_nets -rects [list [list [expr {$lx-2.0}] [expr {$ly-2.0}] [expr {$ux+2.0}] [expr {$uy+2.0}]]]')
    tool.append('power_rail_straps_no_tapcells')
    return True


def connect_power(tool: HammerTool) -> bool:
    tool.append('delete_route_blockages -name reset_ls_rail_keepout')
    tool.append('connect_core_stripes_to_ring')
    tool.append('route_reset_level_shifter_power')
    tool.append('block_placement_under_met2_straps')
    tool.append('set_db $pg_placed_stdcells .place_status placed')
    tool.append('check_drc -limit 0 -out_file power-grid-drc.rpt')
    return True


def expose_pads(tool: HammerTool) -> bool:
    tool.append('set_promoted_macro_pin -insts {frame/gpio* frame/reset_cell} -pins {PAD}')
    tool.append('set_promoted_macro_pin -insts clamp* -pins {VDDIO VSSD VCCD VSSA VDDA}')
    tool.append('assign_io_pins -pins {pad* reset_pad VDD VSS VDDA VDDIO}')
    return True


def finish(tool: HammerTool) -> bool:
    tool.append('check_place placement.rpt')
    tool.append('check_drc -limit 0 -out_file routing-drc.rpt')
    tool.append('write_def -routing chip.def')
    tool.append(f'source {{{ROOT / "io/export-power.tcl"}}}')
    return True
