local helpers = require('nvim-test.helpers')

describe('git status', function()
  local root

  before_each(function()
    helpers.clear()
    root = helpers.fn.tempname()
    helpers.fn.mkdir(root, 'p')
  end)

  after_each(function()
    helpers.fn.delete(root, 'rf')
  end)

  it('checks pinned references without changing the checkout', function()
    helpers.exec_lua(
      [[
      vim.opt.rtp:append('.')
      local root = ...
      local function git(...)
        local output = vim.fn.system({ 'git', ... })
        assert(vim.v.shell_error == 0, output)
        return vim.trim(output)
      end
      local source, clone = root .. '/source', root .. '/clone'
      git('init', '-q', '-b', 'main', source)
      git('-C', source, 'config', 'user.name', 'Test')
      git('-C', source, 'config', 'user.email', 'test@example.test')
      git('-C', source, 'commit', '-q', '--allow-empty', '-m', 'first')
      git('-C', source, 'branch', 'stable')
      git('-C', source, 'tag', '-a', 'v1.0.0', '-m', 'version 1')
      local first = git('-C', source, 'rev-parse', 'HEAD')
      git('clone', '-q', source, clone)
      git('-C', clone, 'checkout', '-q', '-B', 'stable', 'origin/stable')
      git('-C', clone, 'branch', '--unset-upstream')
      git('-C', source, 'checkout', '-q', 'stable')
      git('-C', source, 'commit', '-q', '--allow-empty', '-m', 'second')
      git('-C', source, 'tag', '-a', 'v2.0.0', '-m', 'version 2')
      local expected = git('-C', source, 'rev-parse', 'HEAD')
      local update = require('pckr.async').sync(3, require('pckr.plugin_types.git').updater)
      local function check(spec, target)
        local plugin = vim.tbl_extend('force', { name = 'test', install_path = clone, revs = {} }, spec)
        local done = false
        update(plugin, nil, { check = true }, function() done = true end)
        assert(vim.wait(5000, function() return done end), 'timed out')
        assert(not plugin.err, 'status failed: ' .. tostring(plugin.err))
        assert(plugin.revs[2] == (target or expected), 'wrong target ' .. tostring(plugin.revs[2]))
      end
      check({ branch = 'stable' })
      git('-C', clone, 'checkout', '-q', '--detach', 'v1.0.0')
      check({ tag = '*' })
      check({ tag = 'v2.0.0' })
      check({ tag = 'v1.0.0' }, first)
      check({ commit = expected })
      assert(git('-C', clone, 'rev-parse', 'HEAD') == first, 'status changed checkout')
      git('-C', clone, 'checkout', '-q', 'main')
      check({}, first)
    ]],
      root
    )
  end)
end)
