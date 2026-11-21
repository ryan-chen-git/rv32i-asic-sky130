from pathlib import Path
import re

import hammer.tech as hammer_tech
from hammer.vlsi import HammerTool


def prepare_lvs(tool: HammerTool) -> bool:
    run = Path(tool.run_dir)
    for suffix in ('.lvs_results', '.lvs_results.cls'):
        (run / (tool.top_module + suffix)).unlink(missing_ok=True)

    # Only the supplied IO/reset masters and the sram22 macros are blackboxed.
    # All SCL devices remain in the comparison; flattening SCL hierarchy does
    # not blackbox its devices. (asic-project: SRAM macros added.)
    netlist = '\n'.join(Path(p).read_text() for p in tool.schematic_files)
    masters = sorted(set(re.findall(
        r'^\s+(sky130_(?:ef|fd)_io__\w+|sky130_fd_sc_hvl__lsbufhv2lv_1|simple_por|sram22_\w+)\s',
        netlist, re.M)))
    if not masters:
        raise ValueError('No supplied padframe masters found in the chip LVS netlist')

    libraries = tool.technology.read_libs(
        [hammer_tech.filters.spice_filter], hammer_tech.HammerTechnologyUtils.to_plain_item)
    headers = {}
    core_files = []
    stdcells = set()
    for name in libraries:
        path = Path(name)
        if path.name == 'sram22.spice':
            continue  # Not instantiated; its obsolete external includes are unavailable.
        source = re.sub(r'\n\s*\+\s*', ' ', path.read_text())
        for match in re.finditer(r'^\.SUBCKT\s+(\S+)\s+([^\n]+)', source, re.M | re.I):
            headers[match[1]] = match[2].split()
        if path.name == 'sky130_scl_9T.cdl':
            core_files.append(path)
            stdcells.update(re.findall(r'^\.SUBCKT\s+(\S+)', source, re.M | re.I))
    if not core_files:
        raise ValueError('Missing SCL transistor netlist')

    # sram22 macros: pin declarations come from each macro's own SPICE file
    # (the aggregate sram22.spice is skipped above).
    sram_dir = Path(tool.get_setting('technology.sky130.sram22_sky130_macros'))
    for master in masters:
        if master.startswith('sram22_') and master not in headers:
            spice = sram_dir / master / (master + '.spice')
            source = re.sub(r'\n\s*\+\s*', ' ', spice.read_text())
            match = re.search(r'^\.SUBCKT\s+' + re.escape(master) + r'\s+([^\n]+)', source, re.M | re.I)
            if match:
                headers[master] = match[1].split()

    # Preserve each macro's library interface, including Verilog bus widths.
    stubs = []
    for master in masters:
        if master not in headers:
            raise ValueError('Missing library pin declaration for ' + master)
        ports = {}
        for pin in headers[master]:
            match = re.fullmatch(r'(\w+)\[(\d+)\]', pin)
            if match:
                ports.setdefault(match[1], []).append(int(match[2]))
            else:
                if not re.fullmatch(r'\w+', pin):
                    raise ValueError('Unsupported macro pin ' + pin)
                ports.setdefault(pin, [])
        stubs.append('module ' + master + '(' + ', '.join(ports) + ');')
        for pin, indices in ports.items():
            width = f'[{max(indices)}:{min(indices)}] ' if indices else ''
            stubs.append(f'  inout {width}{pin};')
        stubs.append('endmodule')
    stub_path = run / 'padframe-blackboxes.v'
    stub_path.write_text('\n'.join(stubs) + '\n')

    ctl = Path(tool.lvs_ctl_file)
    text = re.sub(r'^schematic_path .*\n', '', ctl.read_text(), flags=re.M)
    paths = [f'schematic_path "{p}" cdl;' for p in dict.fromkeys(core_files)]
    paths += [f'schematic_path "{p}" verilog -keep_backslash -detect_buses -check_inconsistent_instances;'
              for p in [stub_path] + [Path(p) for p in tool.schematic_files]]
    text = '\n'.join(paths) + '\n' + text
    text += '\nlvs_black_box ' + ' '.join(masters) + ' -black;\n'
    text += 'lvs_exclude_hcell ' + ' '.join(sorted(stdcells)) + ';\n'
    ctl.write_text(text)
    (run / 'blackboxed-cells.txt').write_text('\n'.join(masters) + '\n')
    return True


def check_lvs_result(tool):
    report = Path(tool.run_dir) / (tool.top_module + '.lvs_results.cls')
    if not report.is_file():
        tool.logger.error('Pegasus did not produce an LVS comparison report')
        return False
    match = re.search(r'Run Result\s*:\s*(\w+)', report.read_text())
    if not match or match[1] != 'MATCH':
        tool.logger.error('LVS did not match; see ' + str(report))
        return False
    tool.logger.info('LVS MATCH: core devices and chip wiring; supplied padframe cells and SRAM macros blackboxed')
    return True
