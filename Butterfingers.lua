addon.name      = 'ButterFingers';
addon.author    = 'Destro';
addon.version   = '1.0';
addon.desc      = 'Configurable JA/Item lock delay, 0x00D animation interrupt, and move-while-using-items.';

-- Credits: Memory offset (0xFC) & signatures adapted from ButterFeet / ja0wait.
-- Intended for offline / local LandSandBoat servers (e.g., XI: Forever Offline).

require('common');
require('ffi');
local struct = require('struct');

local wait_delay     = 0.50; -- Default 0.50s (adjust anytime with /bf <seconds>)
local unlock_at      = 0;
local pending        = false;
local using_item     = false;
local item_end_at    = 0;
local item_start_xyz = nil;
local last_0x0D      = nil;

local ENDELAY = {
    pointer = nil,
    patch   = { 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90 },
    orig    = nil,
};

local function set_engage_bypass(enable)
    if (ENDELAY.pointer ~= nil and ENDELAY.pointer ~= 0 and ENDELAY.orig ~= nil) then
        ashita.memory.write_array(ENDELAY.pointer, enable and ENDELAY.patch or ENDELAY.orig);
    end
end

local function interrupt_animation_via_0x0D()
    if (last_0x0D == nil) then
        return;
    end

    local bytes = { string.byte(last_0x0D, 1, #last_0x0D) };
    if (#bytes >= 12) then
        bytes[11] = 0x10;
        AshitaCore:GetPacketManager():AddIncomingPacket(0x00D, bytes);
    end
end

local function capture_current_xyz_bytes()
    local entMgr = AshitaCore:GetMemoryManager():GetEntity();
    local partyMgr = AshitaCore:GetMemoryManager():GetParty();
    if (entMgr == nil or partyMgr == nil) then
        return nil;
    end
    local idx = partyMgr:GetMemberTargetIndex(0);
    if (idx == 0) then
        return nil;
    end
    local x = entMgr:GetLocalPositionX(idx);
    local y = entMgr:GetLocalPositionY(idx);
    local z = entMgr:GetLocalPositionZ(idx);
    -- FFXI 0x015 packet stores floats in X, Z, Y order
    return struct.pack('fff', x, z, y);
end

ashita.events.register('load', 'load_cb', function ()
    local ja_ptr = ashita.memory.find('FFXiMain.dll', 0, '8B81FC00000048', 0x00, 0x00)
                or ashita.memory.find('FFXiMain.dll', 0, '8B81FC00000090', 0x00, 0x00);
    if (ja_ptr ~= nil and ja_ptr ~= 0) then
        ashita.memory.write_uint8(ja_ptr + 6, 0x40);
    end

    ENDELAY.pointer = ashita.memory.find('FFXiMain.dll', 0, '66FF81????????66C781????????0807C3', 0x00, 0x00);
    if (ENDELAY.pointer ~= nil and ENDELAY.pointer ~= 0) then
        ENDELAY.orig = { ashita.memory.read_array(ENDELAY.pointer, 7) };
    end

    set_engage_bypass(false);
    print(string.format('[ButterFingers] Loaded (v2.4)! Delay: %.2fs | Move-Items: ON.', wait_delay));
end);

ashita.events.register('unload', 'unload_cb', function ()
    set_engage_bypass(false);
end);

ashita.events.register('packet_out', 'packet_out_cb', function (e)
    -- 0x015 = Standard Client Position Update packet (bytes 5..16 = X, Z, Y floats)
    if (e.id == 0x015) then
        if (using_item and os.clock() < item_end_at and item_start_xyz ~= nil) then
            local modified = e.data:sub(1, 4) .. item_start_xyz .. e.data:sub(17);
            e.data_modified = modified;
        end
        return;
    end

    -- 0x037 = Use Item packet
    if (e.id == 0x037) then
        set_engage_bypass(false);
        unlock_at      = os.clock() + wait_delay;
        pending        = true;
        using_item     = true;
        item_start_xyz = capture_current_xyz_bytes();
        item_end_at    = os.clock() + 3.0;
        return;
    end

    -- 0x01A = Player Action packet
    if (e.id == 0x01A) then
        local category = struct.unpack('H', e.data, 11);
        -- Block outgoing interrupt/cancel packets while using an item
        if (using_item and os.clock() < item_end_at and (category == 0x06 or category == 0x05)) then
            e.blocked = true;
            return;
        end

        set_engage_bypass(false);
        unlock_at = os.clock() + wait_delay;
        pending   = true;
    end
end);

ashita.events.register('packet_in', 'packet_in_cb', function (e)
    local partyMgr = AshitaCore:GetMemoryManager():GetParty();
    if (partyMgr == nil) then
        return;
    end
    local myId = partyMgr:GetMemberServerId(0);

    if (e.id == 0x00D) then
        local pktId = struct.unpack('I', e.data, 5);
        if (pktId == myId) then
            last_0x0D = e.data;
        end
    end

    if (e.id == 0x028) then
        local actorId = struct.unpack('I', e.data, 6);
        if (actorId == myId) then
            if (pending) then
                unlock_at = os.clock() + wait_delay;
            end
            local cmd_no = bit.band(bit.rshift(struct.unpack('B', e.data, 11), 2), 0x0F);
            -- Category 5 = Finish Item Use, Category 9 = Start Item Use
            if (cmd_no == 5) then
                using_item     = false;
                item_start_xyz = nil;
            end
        end
    end
end);

ashita.events.register('d3d_present', 'present_cb', function ()
    if (using_item and os.clock() >= item_end_at) then
        using_item     = false;
        item_start_xyz = nil;
    end

    if (pending and os.clock() >= unlock_at) then
        pending = false;

        local entMgr = AshitaCore:GetMemoryManager():GetEntity();
        local partyMgr = AshitaCore:GetMemoryManager():GetParty();
        if (entMgr ~= nil and partyMgr ~= nil) then
            local idx = partyMgr:GetMemberTargetIndex(0);
            if (idx ~= 0) then
                local ptr = entMgr:GetActorPointer(idx);
                if (ptr ~= nil and ptr ~= 0) then
                    ashita.memory.write_uint32(ptr + 0xFC, 0);
                end
            end
        end

        interrupt_animation_via_0x0D();
        set_engage_bypass(true);
    end
end);

ashita.events.register('command', 'command_cb', function (e)
    local args = e.command:args();
    if (#args == 0) then
        return;
    end
    local cmd = table.remove(args, 1):lower();
    if (cmd == '/butterfingers' or cmd == '/bf') then
        e.blocked = true;
        local val = table.remove(args, 1);
        if (val ~= nil and tonumber(val) ~= nil) then
            wait_delay = tonumber(val);
            print(string.format('[ButterFingers] Delay set to %.2f seconds.', wait_delay));
        else
            print(string.format('[ButterFingers] Current delay: %.2f seconds. Usage: /bf <seconds>', wait_delay));
        end
    end
end);
