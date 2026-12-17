function removed = guard_path()
%GUARD_PATH Remove user folders that shadow Control System Toolbox classes.
%   A stray user file named like a toolbox class (e.g. StateSpaceModel.m in
%   the user path) breaks ss/pidtune. This removes such folders from the
%   path for the current session only and returns them.
removed = strings(0);
for cls = ["StateSpaceModel", "ss", "tf", "pidtune"]
    w = which("-all", cls);
    for k = 1:numel(w)
        f = string(w{k});
        if ~startsWith(f, string(matlabroot)) && ~contains(f, "built-in") && isfile(f)
            d = string(fileparts(f));
            if ~contains(d, filesep + "+") && contains(path, d)
                rmpath(d);
                removed(end+1) = d; %#ok<AGROW>
                warning("epsim:guard_path", "Removed folder shadowing %s from the session path.", cls);
            end
        end
    end
end
end
