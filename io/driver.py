#!/usr/bin/env python3
from typing import Callable, Optional
from hammer.vlsi import CLIDriver, HammerTool, HammerDriver
from flow import prepare_views, prepare_sim_models, check_sim_result, preserve_pads, floorplan, rails, connect_power, expose_pads, finish, snapshot_layout_lefs
from lvs import prepare_lvs, check_lvs_result

class Driver(CLIDriver):
    def get_extra_sim_hooks(self):
        return [HammerTool.make_pre_insertion_hook('run_vcs', prepare_sim_models),
                HammerTool.make_post_insertion_hook('run_simulation', check_sim_result)]

    def get_extra_synthesis_hooks(self):
        return [HammerTool.make_pre_persistent_hook('init_environment', prepare_views),
                HammerTool.make_post_insertion_hook('init_environment', preserve_pads)]

    def get_extra_par_hooks(self):
        return [HammerTool.make_pre_persistent_hook('init_design', prepare_views),
                HammerTool.make_post_insertion_hook('floorplan_design', floorplan),
                HammerTool.make_pre_insertion_hook('power_straps', rails),
                HammerTool.make_post_insertion_hook('power_straps', connect_power),
                HammerTool.make_replacement_hook('place_pins', expose_pads),
                HammerTool.make_removal_hook('sky130_connect_nets'),
                HammerTool.make_removal_hook('sky130_connect_nets2'),
                HammerTool.make_removal_hook('add_fillers'),
                HammerTool.make_pre_insertion_hook('write_design', finish)]

    def get_extra_drc_hooks(self):
        return [HammerTool.make_pre_persistent_hook('generate_drc_ctl_file', prepare_views)]

    def par_action(self, driver: HammerDriver,
                   append_error_func: Callable[[str], None]) -> Optional[dict]:
        result = self.create_par_action([])(driver, append_error_func)
        if result is not None:
            snapshot_layout_lefs(driver.par_tool)
        return result

    def get_extra_lvs_hooks(self):
        return [HammerTool.make_post_insertion_hook('generate_lvs_ctl_file', prepare_lvs)]

    def lvs_action(self, driver: HammerDriver,
                   append_error_func: Callable[[str], None]) -> Optional[dict]:
        result = self.create_lvs_action([])(driver, append_error_func)
        if result is None or not check_lvs_result(driver.lvs_tool):
            return None
        return result

if __name__ == '__main__':
    Driver().main()
