/*
 * author: wendux
 * email: 824783146@qq.com
 * source code: https://github.com/wendux/Ajax-hook
 */

import { hook } from "./xhr-hook";
import { proxy } from "./xhr-proxy";
import { version } from "./version";
// ah(ajax hook)
export var ah = {
    proxy,
    hook,
    version,
};
