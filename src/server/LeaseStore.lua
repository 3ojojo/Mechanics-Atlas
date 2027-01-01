-- Inject the backend and clock so lease behavior can be checked outside Studio.
local LeaseStore = {}
LeaseStore.__index = LeaseStore

function LeaseStore.new(backend, owner, clock, sleep)
    return setmetatable({backend = backend, owner = owner, clock = clock, sleep = sleep, ttl = 180}, LeaseStore)
end

function LeaseStore:acquire(key)
    local reason = "Cloud load failed"
    for attempt = 1, 3 do
        local ok, record = pcall(function()
            return self.backend:UpdateAsync(key, function(current)
                if current ~= nil and (type(current) ~= "table" or current.schema ~= 1
                    or type(current.data) ~= "table" or current.data.version ~= 1) then
                    reason = "Unsupported saved schema"
                    return nil
                end
                local now = self.clock()
                if current and current.lease and type(current.lease) == "table"
                    and current.lease.owner ~= self.owner and type(current.lease.expires) == "number"
                    and current.lease.expires > now then
                    reason = "Profile is open on another server"
                    return nil
                end
                return {
                    schema = 1, data = current and current.data or {version = 1},
                    lease = {owner = self.owner, expires = now + self.ttl},
                }
            end)
        end)
        if ok and record and record.lease and record.lease.owner == self.owner then
            return {key = key, writable = true, busy = false}, record.data, "Cloud ready"
        end
        if ok then break end
        if attempt < 3 then self.sleep(0.5 * 2 ^ (attempt - 1) + math.random() * 0.2) end
    end
    -- A failed load never receives a writable handle.
    return {key = key, writable = false, busy = false}, nil, reason .. "; session only"
end

function LeaseStore:save(handle, data, release)
    if not handle or not handle.writable then return false, "Session only" end
    if handle.busy then return false, "Save already in progress" end
    if type(data) ~= "table" or data.version ~= 1 then return false, "Invalid snapshot" end
    handle.busy = true
    local success = false
    local status = "Cloud save failed"
    for attempt = 1, 3 do
        local ok, record = pcall(function()
            return self.backend:UpdateAsync(handle.key, function(current)
                if type(current) ~= "table" or current.schema ~= 1 or type(current.lease) ~= "table"
                    or current.lease.owner ~= self.owner then
                    status = "Lease lost; session only"
                    return nil
                end
                return {
                    schema = 1, data = data,
                    lease = not release and {owner = self.owner, expires = self.clock() + self.ttl} or nil,
                }
            end)
        end)
        if ok then
            success = record ~= nil
            if success then status = release and "Saved and released" or "Cloud saved" end
            if not record then handle.writable = false end
            break
        end
        if attempt < 3 then self.sleep(0.5 * 2 ^ (attempt - 1) + math.random() * 0.2) end
    end
    if release and success then handle.writable = false end
    handle.busy = false
    return success, status
end

return LeaseStore
