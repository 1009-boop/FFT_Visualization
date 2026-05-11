%% ==================== TTTR 荧光频谱分析 (GPU 极速版) ====================
clc; clear; close all;

%% -------- 1. 参数设置 --------
folder_path     = "R:\新建文件夹";       % 数据文件夹
fm              = 600e6;                % 调制中心频率 (Hz)
time_start      = 0;                    % 分析起始时间 (s)
time_end        = 1;                    % 分析结束时间 (s)
num_segments    = 1;                    % 时间窗口等分数
freq_span       = 100;                  % 频率半宽 (Hz)
freq_step       = 0.5;                  % 用户期望的查询步进 (Hz)
Bin             = 16;                   % 时间转换因子

% 【输出开关】
enable_plotting = true;   % 设为 true：开启画图并保存到文件夹
enable_matsave  = true;   % 设为 false：不保存 .mat 数据文件

%% -------- 2. 准备工作 & 核心预计算 --------
file_list = dir(fullfile(folder_path, '*.dat'));
num_files = length(file_list);
if num_files == 0
    error('文件夹中没有找到 .dat 文件');
end

freq_vec = (fm-freq_span):freq_step:(fm+freq_span);
num_freq = length(freq_vec);

if enable_plotting
    main_fig = figure('Visible', 'off'); 
end

% 根据真实的物理时间窗口，计算窗口时长
window_time = (time_end - time_start) / num_segments;

fprintf('--- 物理参数分析 ---\n');
fprintf('窗口时长: %.2f 秒\n', window_time);
fprintf('查询频点数: %d 个\n', num_freq);
fprintf('计算模式: 显卡 GPU 并行计算 (NDFT)\n');
fprintf('--------------------\n\n');

%% -------- 3. 批量处理每个文件 --------
for f_idx = 1:num_files
    filename = file_list(f_idx).name;
    fprintf('正在处理 %d/%d: %s\n', f_idx, num_files, filename);
    
    try
        % 读取底层原始时间标签数据
        [intime, ~] = LYLB_TTTR_Fast(fullfile(folder_path, filename));
    catch
        fprintf('  -> 读取失败或格式错误，跳过\n');
        continue;
    end
    
    t_all = intime(:,2) * Bin / 1e12;
    t_edges = linspace(time_start, time_end, num_segments+1);
    
    spectra_mat = zeros(num_freq, num_segments);  
    param_mat   = zeros(num_segments, 4);         
    
    % =====================================================
    % 核心计算区：使用普通循环 + GPU 显卡底层并行加速
    % =====================================================
    for seg_idx = 1:num_segments
        t_seg_start = t_edges(seg_idx);
        t_seg_end   = t_edges(seg_idx+1);
        
        idx_seg = t_all >= t_seg_start & t_all < t_seg_end;
        t_seg   = t_all(idx_seg);
        num_photons = length(t_seg);
        
        if num_photons == 0
            param_mat(seg_idx,:) = [t_seg_start, t_seg_end, 0, 0];
        else
            tic_gpu = tic; 
            
            % 1. 将海量光子时间戳数组推入显存，由 GPU 接管
            t_seg_gpu = gpuArray(t_seg);
            
            % 在显存中预分配结果数组
            spectra_target_gpu = zeros(num_freq, 1, 'gpuArray');
            
            % 2. 在 GPU 内极速遍历频点执行复指数运算
            % 提示：这里的循环在外层，但内部的 sum(exp(...)) 是百万级数据的全阵列并行运算，极快
            for k = 1:num_freq
                f_current = freq_vec(k);
                spectra_target_gpu(k) = abs(sum(exp(-1i * 2 * pi * f_current * t_seg_gpu)));
            end
            
            % 3. 运算完毕，将结果拉回主板内存，交还 CPU 后续处理
            spectra_target = gather(spectra_target_gpu);
            
            fft_time = toc(tic_gpu); 
            
            % 记录结果
            spectra_mat(:, seg_idx) = spectra_target;
            param_mat(seg_idx,:) = [t_seg_start, t_seg_end, num_photons, fft_time];
            
            % 实时打印进度，彻底告别"假死"
            fprintf('  窗口 %02d (光子数=%8d): GPU 运算耗时 %.4f 秒\n', ...
                seg_idx, num_photons, fft_time);
        end
    end
    % =====================================================
    
    %% -------- 4. 导出与可视化 --------
    [~, safe_filename, ~] = fileparts(filename); 
    time_tag = sprintf('%0.3f_%0.3f_s_%dseg_%0.1fHz', time_start, time_end, num_segments, freq_step);
    time_tag = strrep(time_tag, '.', '_');
    
    if enable_matsave
        mat_name = fullfile(folder_path, [safe_filename, '_', time_tag, '.mat']);
        save(mat_name, 'freq_vec', 'spectra_mat', 'param_mat');
    end
    
    if enable_plotting
        valid_idx = find(param_mat(:,3) > 0); 
        num_valid = length(valid_idx);
        
        if num_valid > 0
            clf(main_fig); 
            set(main_fig, 'Visible', 'off'); 
            
            nrow = ceil(sqrt(num_valid));
            ncol = ceil(num_valid/nrow);
            t_layout = tiledlayout(main_fig, nrow, ncol, 'TileSpacing', 'compact', 'Padding', 'compact');
            
            for i = 1:num_valid
                curr_seg = valid_idx(i); 
                nexttile(t_layout); 
                hold on;
                plot(freq_vec, spectra_mat(:,curr_seg), 'o-', 'MarkerSize', 4, 'LineWidth', 1);
                grid on;
                xlabel('Frequency (Hz)');
                ylabel('Amplitude');
                title(sprintf('Window %d', curr_seg));
                
                % 图例显示 GPU 耗时
                txt = sprintf('t=[%.3f,%.3f] s\nN=%d\nGPU Time: %.4f s', ...
                    param_mat(curr_seg,1), param_mat(curr_seg,2), param_mat(curr_seg,3), param_mat(curr_seg,4));
                
                xlim([freq_vec(1), freq_vec(end)]);
                ylim([min(spectra_mat(:,curr_seg))*0.9, max(spectra_mat(:,curr_seg))*1.1]);
                text(0.05, 0.95, txt, 'Units', 'normalized', 'VerticalAlignment', 'top', ...
                    'FontSize', 8, 'BackgroundColor', 'w', 'EdgeColor', 'k', 'Margin', 1);
            end
            
            img_name = fullfile(folder_path, [safe_filename, '_', time_tag, '.png']);
            print(main_fig, img_name, '-dpng', '-r100');
            drawnow; 
        end
    end
    
    fprintf('  -> 本文件处理完成\n\n');
end

if enable_plotting && exist('main_fig', 'var') && isvalid(main_fig)
    close(main_fig);
end
fprintf('=== 任务结束，所有数据已处理完毕 ===\n');

%% ==================== 数据读取函数 ====================
function [Data, Mar] = LYLB_TTTR_Fast(str)
    fid = fopen(str, 'r');
    dat = fread(fid, [4, Inf], 'uint8=>double')';
    fclose(fid);
    
    if isempty(dat)
        Data = []; Mar = []; return;
    end
    
    if isequal(dat(1,:), [235 144 183 19]) 
        Data = [bitand(bitshift(dat(:,1),-7),1), ...
                bitand(bitshift(dat(:,1),-1),63), ...
                (bitshift(bitand(dat(:,3),3),8) + dat(:,4)), ...
                (bitshift(bitand(dat(:,1),1),14) + bitshift(dat(:,2),6) + bitshift(dat(:,3),-2))];
        is_overflow = (Data(:,2) == 63); 
        Data(:,3) = Data(:,3) + cumsum(is_overflow) * 1024; 
        id = (Data(:,1) == 1); Mar = Data(id, 2:2:4);
    else 
        Data = [bitand(bitshift(dat(:,1),-7),1), ...
                bitand(bitshift(dat(:,1),-1),63), ...
                (bitshift(bitand(dat(:,1),1),24) + bitshift(dat(:,2),16) + bitshift(dat(:,3),8) + dat(:,4))];
        is_overflow = (Data(:,2) == 63);
        Data(:,3) = Data(:,3) + cumsum(is_overflow) * (bitshift(1,25) + 1);
        id = (Data(:,1) == 1); Mar = Data(id, 2:3);
        try d = (Mar(:,1) <= 4); Mar = Mar(d, 2); catch; end
    end
    id = (Data(:,1) == 0); Data = Data(id, 2:end);
end