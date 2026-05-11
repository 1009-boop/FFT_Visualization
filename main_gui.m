function main_gui()
% TTTR 频谱分析平台 - 交互式可视化界面
% 整合 NUFFT 时频分析和 FFT 窗口频谱分析

%#ok<*NASGU>

%% ==================== 路径初始化 ====================
base_dir = fileparts(mfilename('fullpath'));
save_pic_dir = fullfile(base_dir, 'save_pic');
data_dir     = fullfile(base_dir, 'data');
if ~isfolder(save_pic_dir), mkdir(save_pic_dir); end
if ~isfolder(data_dir),     mkdir(data_dir);     end

%% ==================== 创建主窗口 ====================
fig = uifigure('Name', 'TTTR 频谱分析平台', ...
               'Position', [40, 30, 1520, 880], ...
               'Color', [0.94 0.94 0.97], ...
               'Resize', 'on');

%% ==================== 主布局 ====================
main_grid = uigridlayout(fig, [1, 2], ...
    'ColumnWidth', {370, '1x'}, ...
    'Padding', [10, 10, 10, 10], ...
    'ColumnSpacing', 10);

%% ============ 左侧：控制面板 ============
ctrl_panel = uipanel(main_grid, ...
    'Title', ' 控制面板 ', ...
    'FontSize', 14, 'FontWeight', 'bold', ...
    'BackgroundColor', [1 1 1], ...
    'BorderType', 'line', ...
    'HighlightColor', [0.3 0.5 0.7]);

% 控制面板网格: 19 行
ctrl_grid = uigridlayout(ctrl_panel, [19, 1], ...
    'RowHeight', {26, 50, 8, 24, 32, 6, 22, 32, 32, 32, 28, 6, 22, 32, 32, 32, 10, 48, '1x'}, ...
    'Padding', [14, 10, 14, 14], ...
    'RowSpacing', 3);

% ---- 文件选择 ----
uilabel(ctrl_grid, 'Text', '📁 数据文件', ...
    'FontSize', 15, 'FontWeight', 'bold', 'FontColor', [0.2 0.2 0.2]);

file_row = uigridlayout(ctrl_grid, [1, 2], ...
    'ColumnWidth', {'1x', 70}, ...
    'Padding', [0, 0, 0, 0], 'ColumnSpacing', 6);

file_path_field = uieditfield(file_row, 'text', ...
    'Value', '', 'Placeholder', '请选择 .dat 文件...', ...
    'Editable', 'off', 'FontSize', 13);

uibutton(file_row, 'push', ...
    'Text', '浏览...', 'FontSize', 13, ...
    'BackgroundColor', [0.4 0.7 0.4], 'FontColor', [1 1 1], 'FontWeight', 'bold', ...
    'ButtonPushedFcn', @(src, evt) browse_callback());

% ---- 分隔 ----
uilabel(ctrl_grid, 'Text', '');

% ---- 共用参数 ----
uilabel(ctrl_grid, 'Text', '⚙ 共用参数 (两个分析共用)', ...
    'FontSize', 14, 'FontWeight', 'bold', 'FontColor', [0.2 0.2 0.2]);

[fm_field, ~] = make_param_row(ctrl_grid, 'fm (中心频率, Hz)', 585000000, '%d');

% ---- 分隔 ----
uilabel(ctrl_grid, 'Text', '');

% ---- NUFFT 参数 ----
uilabel(ctrl_grid, 'Text', '── NUFFT 时频分析 ──', ...
    'FontSize', 14, 'FontWeight', 'bold', 'FontColor', [0.15 0.4 0.7]);

[n_t0_field, n_t1_field] = make_two_param_row(ctrl_grid, ...
    't_start', 0, '%.3f', 't_end', 1, '%.3f');

[n_seg_field, ~] = make_param_row(ctrl_grid, 'num_segments (分段数)', 500, '%d');

[n_span_field, n_step_field] = make_two_param_row(ctrl_grid, ...
    'freq_span', 50000, '%d', 'freq_step', 100, '%d');

norm_cb = uicheckbox(ctrl_grid, ...
    'Text', '☑ 光子数归一化', 'Value', true, 'FontSize', 13);

% ---- 分隔 ----
uilabel(ctrl_grid, 'Text', '');

% ---- FFT 参数 ----
uilabel(ctrl_grid, 'Text', '── FFT 窗口分析 ──', ...
    'FontSize', 14, 'FontWeight', 'bold', 'FontColor', [0.7 0.35 0.1]);

[f_t0_field, f_t1_field] = make_two_param_row(ctrl_grid, ...
    't_start', 0, '%.3f', 't_end', 1, '%.3f');

[f_seg_field, ~] = make_param_row(ctrl_grid, 'num_segments (分段数)', 1, '%d');

[f_span_field, f_step_field] = make_two_param_row(ctrl_grid, ...
    'freq_span', 100, '%d', 'freq_step', 0.5, '%.1f');

% ---- 分隔 ----
uilabel(ctrl_grid, 'Text', '');

% ---- 运行按钮 ----
run_btn = uibutton(ctrl_grid, 'push', ...
    'Text', '▶  开始分析', ...
    'FontSize', 18, 'FontWeight', 'bold', ...
    'BackgroundColor', [0.2 0.5 0.85], 'FontColor', [1 1 1], ...
    'ButtonPushedFcn', @(src, evt) run_callback());

%% ============ 右侧：图片 + 信息区 ============
right_grid = uigridlayout(main_grid, [2, 1], ...
    'RowHeight', {'1x', 115}, ...
    'Padding', [0, 0, 0, 0], 'RowSpacing', 6);

img_grid = uigridlayout(right_grid, [1, 2], ...
    'ColumnWidth', {'1x', '1x'}, ...
    'Padding', [0, 0, 0, 0], 'ColumnSpacing', 6);

% NUFFT 图片窗口
nufft_img_panel = uipanel(img_grid, ...
    'Title', ' NUFFT 时频谱 (Time-Frequency Spectrum) ', ...
    'FontSize', 12, 'FontWeight', 'bold', ...
    'BackgroundColor', [1 1 1], 'BorderType', 'line', 'HighlightColor', [0.3 0.5 0.7]);
ax_nufft = uiaxes(nufft_img_panel);
ax_nufft.XLabel.String = 'Time (s)';
ax_nufft.YLabel.String = 'Frequency offset from f_m (Hz)';
ax_nufft.FontSize = 10;
ax_nufft.Box = 'on';
title(ax_nufft, '等待分析...', 'FontSize', 13, 'FontWeight', 'normal', 'Color', [0.5 0.5 0.5]);
colormap(ax_nufft, 'turbo');

% FFT 图片窗口
fft_img_panel = uipanel(img_grid, ...
    'Title', ' FFT 窗口频谱 (Window Spectrum) ', ...
    'FontSize', 12, 'FontWeight', 'bold', ...
    'BackgroundColor', [1 1 1], 'BorderType', 'line', 'HighlightColor', [0.3 0.5 0.7]);
ax_fft = uiaxes(fft_img_panel);
ax_fft.XLabel.String = 'Frequency (Hz)';
ax_fft.YLabel.String = 'Amplitude';
ax_fft.FontSize = 10;
ax_fft.Box = 'on';
title(ax_fft, '等待分析...', 'FontSize', 13, 'FontWeight', 'normal', 'Color', [0.5 0.5 0.5]);

% 底部信息面板
info_panel = uipanel(right_grid, ...
    'Title', ' 运行信息 ', ...
    'FontSize', 12, 'FontWeight', 'bold', ...
    'BackgroundColor', [1 1 1], 'BorderType', 'line', 'HighlightColor', [0.5 0.5 0.5]);

info_grid = uigridlayout(info_panel, [2, 4], ...
    'RowHeight', {28, 28}, ...
    'ColumnWidth', {130, 150, 130, 150}, ...
    'Padding', [14, 8, 14, 8], 'RowSpacing', 4, 'ColumnSpacing', 10);

uilabel(info_grid, 'Text', 'NUFFT 耗时:', 'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
nufft_time_label = uilabel(info_grid, 'Text', '-- s', 'FontSize', 12, 'FontColor', [0.2 0.5 0.85]);

uilabel(info_grid, 'Text', 'FFT 耗时:', 'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
fft_time_label = uilabel(info_grid, 'Text', '-- s', 'FontSize', 12, 'FontColor', [0.2 0.5 0.85]);

uilabel(info_grid, 'Text', 'NUFFT 总光子数:', 'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
nufft_photon_label = uilabel(info_grid, 'Text', '--', 'FontSize', 12, 'FontColor', [0.2 0.5 0.85]);

uilabel(info_grid, 'Text', 'FFT 总光子数:', 'FontSize', 12, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
fft_photon_label = uilabel(info_grid, 'Text', '--', 'FontSize', 12, 'FontColor', [0.2 0.5 0.85]);

%% ==================== 回调函数 ====================

state = struct();
state.file_path = '';
state.running = false;

    % --- 文件浏览 ---
    function browse_callback()
        [file, folder] = uigetfile({'*.dat', 'TTTR 数据文件 (*.dat)'; ...
                                    '*.*', '所有文件 (*.*)'}, ...
                                    '选择 .dat 数据文件');
        if file ~= 0
            state.file_path = fullfile(folder, file);
            file_path_field.Value = state.file_path;
        end
    end

    % --- 读取双参数行 ---
    function [v1, v2] = read_two_fields(f1, f2)
        v1 = str2double(f1.Value);
        v2 = str2double(f2.Value);
        if isnan(v1) || isnan(v2)
            error('参数解析失败');
        end
    end

    % --- 运行分析 ---
    function run_callback()
        if state.running, return; end

        if isempty(state.file_path) || ~isfile(state.file_path)
            uialert(fig, '请先选择一个有效的 .dat 数据文件！', '文件错误', 'Icon', 'warning');
            return;
        end

        % ---- 读取共用参数 ----
        try
            shared_fm = str2double(fm_field.Value);
            if isnan(shared_fm)
                error('fm 参数无效');
            end
        catch
            uialert(fig, '共用参数解析失败，请检查 fm 是否为有效数字。', '参数错误', 'Icon', 'error');
            return;
        end

        % ---- 读取 NUFFT 参数 ----
        try
            n_p.fm          = shared_fm;
            [n_p.time_start, n_p.time_end] = read_two_fields(n_t0_field, n_t1_field);
            n_p.num_segments = round(str2double(n_seg_field.Value));
            [n_p.freq_span, n_p.freq_step] = read_two_fields(n_span_field, n_step_field);
            n_p.use_photon_normalization = norm_cb.Value;
        catch
            uialert(fig, 'NUFFT 参数解析失败，请检查所有 NUFFT 参数是否为有效数字。', '参数错误', 'Icon', 'error');
            return;
        end

        % ---- 读取 FFT 参数 ----
        try
            f_p.fm          = shared_fm;
            [f_p.time_start, f_p.time_end] = read_two_fields(f_t0_field, f_t1_field);
            f_p.num_segments = round(str2double(f_seg_field.Value));
            [f_p.freq_span, f_p.freq_step] = read_two_fields(f_span_field, f_step_field);
        catch
            uialert(fig, 'FFT 参数解析失败，请检查所有 FFT 参数是否为有效数字。', '参数错误', 'Icon', 'error');
            return;
        end

        % ---- 参数校验 ----
        for p = {n_p, f_p}
            pp = p{1};
            if pp.time_end <= pp.time_start
                uialert(fig, 'time_end 必须大于 time_start！', '参数错误', 'Icon', 'warning');
                return;
            end
            if pp.num_segments < 1
                uialert(fig, 'num_segments 必须 >= 1！', '参数错误', 'Icon', 'warning');
                return;
            end
            if pp.freq_span <= 0 || pp.freq_step <= 0
                uialert(fig, 'freq_span 和 freq_step 必须 > 0！', '参数错误', 'Icon', 'warning');
                return;
            end
        end

        % ---- 更新 UI 状态 ----
        state.running = true;
        run_btn.Text = '⏳ 运行中...';
        run_btn.BackgroundColor = [0.7 0.4 0.0];
        run_btn.Enable = 'off';
        drawnow;

        % ---- 文件命名 ----
        [~, base_name, ~] = fileparts(state.file_path);
        base_name = regexprep(base_name, '[<>:"|?*()（）]', '_');
        time_stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));

        % ========== 1. NUFFT 分析 ==========
        try
            nufft_result = fft_nufft_analysis(state.file_path, n_p);
        catch ME
            state.running = false;
            run_btn.Text = '▶  开始分析';
            run_btn.BackgroundColor = [0.2 0.5 0.85];
            run_btn.Enable = 'on';
            uialert(fig, sprintf('NUFFT 分析失败:\n%s', ME.message), '分析错误', 'Icon', 'error');
            return;
        end

        % --- 绘制 NUFFT ---
        cla(ax_nufft);
        imagesc(ax_nufft, nufft_result.time_centers, nufft_result.freq_offset, nufft_result.spectra_matrix);
        axis(ax_nufft, 'xy');
        colormap(ax_nufft, 'turbo');
        cb1 = colorbar(ax_nufft);
        if n_p.use_photon_normalization
            cb1.Label.String = 'Normalized amplitude (a.u.)';
        else
            cb1.Label.String = 'Amplitude (a.u.)';
        end
        title(ax_nufft, sprintf('NUFFT Time-Frequency Spectrum (f_m = %.3e Hz)', n_p.fm), ...
            'FontSize', 12, 'FontWeight', 'bold');
        xlabel(ax_nufft, 'Time (s)');
        ylabel(ax_nufft, 'Frequency offset from f_m (Hz)');
        ax_nufft.FontSize = 10;
        grid(ax_nufft, 'on');

        save_nufft_pic(nufft_result, n_p, base_name, time_stamp);
        save_nufft_data(nufft_result, n_p, base_name, time_stamp);

        % ========== 2. FFT 分析 ==========
        try
            fft_result = fft_window_analysis(state.file_path, f_p);
        catch ME
            state.running = false;
            run_btn.Text = '▶  开始分析';
            run_btn.BackgroundColor = [0.2 0.5 0.85];
            run_btn.Enable = 'on';
            nufft_time_label.Text = sprintf('%.3f s', nufft_result.elapsed_time);
            nufft_photon_label.Text = sprintf('%d', nufft_result.total_photons);
            uialert(fig, sprintf('FFT 窗口分析失败:\n%s', ME.message), '分析错误', 'Icon', 'error');
            return;
        end

        % --- 绘制 FFT：tiledlayout 多窗口子图 ---
        delete(allchild(fft_img_panel));

        valid_idx = find(fft_result.param_mat(:, 3) > 0);
        num_valid = length(valid_idx);

        if num_valid == 0
            ax_empty = uiaxes(fft_img_panel);
            title(ax_empty, '无有效数据窗口', 'FontSize', 14, 'Color', [0.8 0.3 0.3]);
        else
            nrow = ceil(sqrt(num_valid));
            ncol = ceil(num_valid / nrow);
            sub_grid = uigridlayout(fft_img_panel, [nrow, ncol], ...
                'Padding', [2, 2, 2, 2], 'RowSpacing', 2, 'ColumnSpacing', 2);

            for i = 1:num_valid
                curr_seg = valid_idx(i);
                ax = uiaxes(sub_grid);
                hold(ax, 'on');
                plot(ax, fft_result.freq_vec, fft_result.spectra_mat(:, curr_seg), ...
                    'o-', 'MarkerSize', 3, 'LineWidth', 1);
                grid(ax, 'on');
                xlabel(ax, 'Frequency (Hz)');
                ylabel(ax, 'Amplitude');
                title(ax, sprintf('Window %d', curr_seg));

                xlim(ax, [fft_result.freq_vec(1), fft_result.freq_vec(end)]);
                if max(fft_result.spectra_mat(:, curr_seg)) > 0
                    ylim(ax, [min(fft_result.spectra_mat(:, curr_seg)) * 0.9, ...
                              max(fft_result.spectra_mat(:, curr_seg)) * 1.1]);
                end

                txt = sprintf('t=[%.3f,%.3f] s\nN=%d\nGPU Time: %.4f s', ...
                    fft_result.param_mat(curr_seg, 1), fft_result.param_mat(curr_seg, 2), ...
                    fft_result.param_mat(curr_seg, 3), fft_result.param_mat(curr_seg, 4));
                text(ax, 0.05, 0.95, txt, 'Units', 'normalized', ...
                    'VerticalAlignment', 'top', 'FontSize', 6, ...
                    'BackgroundColor', 'w', 'EdgeColor', 'k', 'Margin', 1);
                ax.FontSize = 7;
            end
        end

        save_fft_pic(fft_result, f_p, base_name, time_stamp);
        save_fft_data(fft_result, f_p, base_name, time_stamp);

        % ========== 更新运行信息 ==========
        nufft_time_label.Text = sprintf('%.3f s', nufft_result.elapsed_time);
        nufft_photon_label.Text = sprintf('%d', nufft_result.total_photons);
        fft_time_label.Text = sprintf('%.3f s', fft_result.elapsed_time);
        fft_photon_label.Text = sprintf('%d', fft_result.total_photons);

        state.running = false;
        run_btn.Text = '▶  开始分析';
        run_btn.BackgroundColor = [0.2 0.7 0.5];
        run_btn.Enable = 'on';

        fprintf('\n===== 分析完成 =====\n');
        fprintf('NUFFT 耗时: %.3f s, 总光子数: %d\n', nufft_result.elapsed_time, nufft_result.total_photons);
        fprintf('FFT   耗时: %.3f s, 总光子数: %d\n', fft_result.elapsed_time, fft_result.total_photons);
        fprintf('图片保存至: save_pic/\n');
        fprintf('数据保存至: data/\n');
    end

%% ==================== 保存函数 ====================

    function save_nufft_pic(result, p, base_name, time_stamp)
        f = figure('Visible', 'off', 'Position', [100, 100, 1000, 600]);
        imagesc(result.time_centers, result.freq_offset, result.spectra_matrix);
        axis xy; colormap turbo;
        cb = colorbar;
        if p.use_photon_normalization
            ylabel(cb, 'Normalized amplitude (a.u.)');
        else
            ylabel(cb, 'Amplitude (a.u.)');
        end
        xlabel('Time (s)'); ylabel('Frequency offset from f_m (Hz)');
        title(sprintf('NUFFT Time-Frequency Spectrum (f_m = %.3e Hz)', p.fm));
        set(gca, 'FontSize', 11); grid on;
        fname = fullfile(save_pic_dir, sprintf('%s_%.0fHz_%s_nufft.png', base_name, p.fm, time_stamp));
        print(f, fname, '-dpng', '-r150');
        close(f);
        fprintf('已保存图片: %s\n', fname);
    end

    function save_fft_pic(result, p, base_name, time_stamp)
        valid_idx = find(result.param_mat(:, 3) > 0);
        num_valid = length(valid_idx);
        if num_valid == 0, return; end

        f = figure('Visible', 'off', 'Position', [100, 100, 1200, 900]);
        nrow = ceil(sqrt(num_valid));
        ncol = ceil(num_valid / nrow);
        t_layout = tiledlayout(f, nrow, ncol, 'TileSpacing', 'compact', 'Padding', 'compact');
        title(t_layout, sprintf('FFT Window Spectrum (f_m = %.3e Hz)', p.fm));

        for i = 1:num_valid
            curr_seg = valid_idx(i);
            nexttile(t_layout); hold on;
            plot(result.freq_vec, result.spectra_mat(:, curr_seg), ...
                'o-', 'MarkerSize', 4, 'LineWidth', 1);
            grid on;
            xlabel('Frequency (Hz)'); ylabel('Amplitude');
            title(sprintf('Window %d', curr_seg));
            xlim([result.freq_vec(1), result.freq_vec(end)]);
            if max(result.spectra_mat(:, curr_seg)) > 0
                ylim([min(result.spectra_mat(:, curr_seg)) * 0.9, ...
                      max(result.spectra_mat(:, curr_seg)) * 1.1]);
            end
            txt = sprintf('t=[%.3f,%.3f] s\nN=%d\nGPU Time: %.4f s', ...
                result.param_mat(curr_seg, 1), result.param_mat(curr_seg, 2), ...
                result.param_mat(curr_seg, 3), result.param_mat(curr_seg, 4));
            text(0.05, 0.95, txt, 'Units', 'normalized', ...
                'VerticalAlignment', 'top', 'FontSize', 8, ...
                'BackgroundColor', 'w', 'EdgeColor', 'k', 'Margin', 1);
        end

        fname = fullfile(save_pic_dir, sprintf('%s_%.0fHz_%s_window.png', base_name, p.fm, time_stamp));
        print(f, fname, '-dpng', '-r150');
        close(f);
        fprintf('已保存图片: %s\n', fname);
    end

    function save_nufft_data(result, p, base_name, time_stamp)
        spectra_matrix = result.spectra_matrix;
        time_centers   = result.time_centers;
        freq_offset    = result.freq_offset;
        photon_counts  = result.photon_counts;
        total_photons  = result.total_photons;
        elapsed_time   = result.elapsed_time;
        fm = p.fm;
        fname = fullfile(data_dir, sprintf('%s_%.0fHz_%s_nufft.mat', base_name, p.fm, time_stamp));
        save(fname, 'spectra_matrix', 'time_centers', 'freq_offset', ...
             'photon_counts', 'total_photons', 'elapsed_time', 'fm');
        fprintf('已保存数据: %s\n', fname);
    end

    function save_fft_data(result, p, base_name, time_stamp)
        spectra_mat = result.spectra_mat;
        freq_vec    = result.freq_vec;
        param_mat   = result.param_mat;
        total_photons = result.total_photons;
        elapsed_time  = result.elapsed_time;
        fm = p.fm;
        fname = fullfile(data_dir, sprintf('%s_%.0fHz_%s_window.mat', base_name, p.fm, time_stamp));
        save(fname, 'spectra_mat', 'freq_vec', 'param_mat', ...
             'total_photons', 'elapsed_time', 'fm');
        fprintf('已保存数据: %s\n', fname);
    end
end

%% ==================== 辅助函数 ====================
function [field, row_grid] = make_param_row(parent_grid, label_text, default_val, format_str)
    row_grid = uigridlayout(parent_grid, [1, 2], ...
        'ColumnWidth', {180, '1x'}, ...
        'Padding', [0, 0, 0, 0], 'ColumnSpacing', 6);

    uilabel(row_grid, 'Text', label_text, ...
        'FontSize', 13, 'HorizontalAlignment', 'right');

    field = uieditfield(row_grid, 'text', ...
        'Value', sprintf(format_str, default_val), ...
        'FontSize', 13, 'HorizontalAlignment', 'center');
end

function [field1, field2] = make_two_param_row(parent_grid, ...
        label1, default1, fmt1, label2, default2, fmt2)
    row_grid = uigridlayout(parent_grid, [1, 4], ...
        'ColumnWidth', {65, 75, 65, 75}, ...
        'Padding', [0, 0, 0, 0], 'ColumnSpacing', 4);

    uilabel(row_grid, 'Text', label1, ...
        'FontSize', 12, 'HorizontalAlignment', 'right');

    field1 = uieditfield(row_grid, 'text', ...
        'Value', sprintf(fmt1, default1), ...
        'FontSize', 13, 'HorizontalAlignment', 'center');

    uilabel(row_grid, 'Text', label2, ...
        'FontSize', 12, 'HorizontalAlignment', 'right');

    field2 = uieditfield(row_grid, 'text', ...
        'Value', sprintf(fmt2, default2), ...
        'FontSize', 13, 'HorizontalAlignment', 'center');
end
