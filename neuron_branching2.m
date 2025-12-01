% 创建网格数据
[x,y] = meshgrid(-8:0.3:8);  % 网格数据
frames = 50;  % 总帧数
% ===== 参数配置 =====
show_grid = false;       % 是否显示网格线
bottom_alpha = 0.35;     % 底层膜透明度
top_alpha = 0.35;        % 顶膜透明度
bottom_base_height = -1.45; % 底膜基础高度
top_base_height = 1.45;  % 顶膜基础高度
middle_base_height = -16.0; % 中间膜基础高度
fusion_threshold = 0.65; % 融合阈值
arrow_scale = 1.0;      % 箭头缩放因子
speed_threshold = 0.1; % 最小速度阈值（过滤小箭头）
max_arrow_speed = 1.5;  % 最大速度阈值（过滤异常大箭头）
max_speed = max_arrow_speed; % 颜色映射最大值（与最大箭头速度一致）
arrow_density = 2;      % 箭头密度
arrow_line_width = 0.6; % 箭头线条粗细
arrow_head_size = 0.6;  % 箭头头部大小比例
center_region_threshold = 0.3;  % 中心区域阈值
middle_amplitude = 0.1; % 中间膜中心突出幅度
middle_height = 30;    % 中间膜中心突出高度
middle_alpha = 0.6;    % 中间膜透明度
middle_noise_strength = 0.1; % 中间膜噪声强度
% 椭球体参数配置
ellipsoid_a = 12;       % 椭球体X轴半轴长度
ellipsoid_b = 12;       % 椭球体Y轴半轴长度
ellipsoid_c = 12;       % 椭球体Z轴半轴长度（控制扁平程度）
ellipsoid_offset = 0.5;  % 椭球体整体偏移量（控制基础高度）
% 三个膜的箭头显示控制参数
show_arrow_bottom = false;   % 控制底膜箭头显示
show_arrow_top = false;      % 控制顶膜箭头显示
show_arrow_middle = true;   % 控制中间膜箭头显示
% 初始帧和结束帧突起调整参数
initial_frame_amplitude_scale = 0.5;  % 初始帧突起幅度缩放
initial_frame_shift_scale = 0.5;      % 初始帧垂直偏移缩放
final_frame_amplitude_scale = 0.5;    % 结束帧突起幅度缩放
final_frame_shift_scale = 0.5;        % 结束帧垂直偏移缩放
% ====================

% 预计算随机种子序列
rng(42);  % 固定随机种子
noise_seeds = rand(frames, 5);  % 每帧5个随机种子
% 存储各帧的高度数据
z_bottom_all = zeros(frames, size(x,1), size(x,2));
z_top_all = zeros(frames, size(x,1), size(x,2));
z_middle_all = zeros(frames, size(x,1), size(x,2)); % 中间膜高度数据
membrane_distances = zeros(frames, 1); % 每帧膜间距

% 预计算所有帧的高度数据
fprintf('预计算高度数据...\n');
for j = 1:frames
    % 时间相位
    phase_bottom = 2*pi * j/frames;
    phase_middle = 2*pi * j/frames + pi/3; % 中间膜相位偏移
    
    % 底层膜随机律动（复用噪声）
    t = j/frames;
    noise = 0;
    for k = 1:5  % 多频率噪声叠加，产生不规则律动
        freq = 2^k;
        amp = 0.2/k;
        noise = noise + amp * sin(freq*x + noise_seeds(j,k)*100) .* sin(freq*y + noise_seeds(j,k)*200);
    end
    membrane_shift = 0.3 * noise;  % 底膜的基础律动
    
    % 中心区域与边缘区域区分
    distance_from_center = sqrt(x.^2 + y.^2);
    pulse_influence = exp(-(distance_from_center/2).^2); % 中心区域影响（中心大，边缘小）
    membrane_influence = 1 - pulse_influence; % 边缘区域影响（边缘大，中心小）
    
    % 中心基础形状（确保为正，参考底膜）
    base = sin(sqrt(x.^2+y.^2))./sqrt(x.^2+y.^2+eps);
    base_positive = abs(base);  % 确保基础形状为正，避免负值导致向下突出
    
    % 底膜Z值计算
    bottom_amplitude = 2 * (1 + 0.5*sin(phase_bottom));
    bottom_vertical_shift = 0.5 * sin(phase_bottom) + 0.5;
    
    z_bottom = bottom_base_height + ...
        membrane_shift .* membrane_influence + ...  % 边缘不规则律动
        (base_positive * bottom_amplitude + bottom_vertical_shift) .* pulse_influence; % 中心向上突出
    
    % 顶膜效果
    top_membrane_base = top_base_height;
    top_membrane_dip = -1.0 * base_positive * bottom_amplitude;
    top_noise = -membrane_shift;
    z_top = top_membrane_base + top_membrane_dip + top_noise;
    
    % 中间膜效果
    ellipsoid_term = 1 - (x./ellipsoid_a).^2 - (y./ellipsoid_b).^2;
    ellipsoid_term(ellipsoid_term < 0) = 0;  % 确保根号内非负
    ellipsoid_base = sqrt(ellipsoid_term) * ellipsoid_c;  % 椭球体表面高度
    
    middle_min_offset = 0.5;  % 最小向上偏移量
    middle_oscillation = 0.3 * sin(phase_middle);  % 周期性振荡
    middle_base_offset = middle_min_offset + abs(middle_oscillation);  % 总基础偏移
    
    middle_center_peak = middle_amplitude * base_positive * middle_height * (1 + 0.5*sin(phase_middle));
    middle_edge_shift = middle_noise_strength * noise;  % 边缘区域噪声
    
    z_middle = middle_base_height + ...
        ellipsoid_base + ...  % 椭球体基础形状
        middle_base_offset + ...  % 基础向上偏移
        middle_center_peak .* pulse_influence + ...  % 中心突出效果
        middle_edge_shift .* membrane_influence;  % 边缘动态效果
    
    % 融合效果
    distance_between_membranes = z_top - z_bottom;
    membrane_distances(j) = mean(distance_between_membranes(:));
    fusion_mask = distance_between_membranes < fusion_threshold;
    
    if any(fusion_mask(:))
        z_fusion = (z_top + z_bottom) / 2;
        z_bottom(fusion_mask) = z_fusion(fusion_mask);
        z_top(fusion_mask) = z_fusion(fusion_mask);
    end
    
    % 存储高度数据
    z_bottom_all(j,:,:) = z_bottom;
    z_top_all(j,:,:) = z_top;
    z_middle_all(j,:,:) = z_middle;
    
    fprintf('预计算帧 %d/%d\r', j, frames);
end
fprintf('\n');

% 找到膜间距最大的起始帧
[~, start_frame_idx] = max(membrane_distances);
fprintf('起始帧: %d (膜间距最大)\n', start_frame_idx);
% 计算结束帧索引（循环播放时需要与起始帧衔接）
end_frame_idx = mod(start_frame_idx + frames - 1 - 1, frames) + 1;
fprintf('结束帧: %d\n', end_frame_idx);

% 调整初始帧的中央突起高度
frame_idx = start_frame_idx;
phase_bottom = 2*pi * frame_idx/frames;
% 初始帧使用降低后的突起参数
reduced_amplitude = 2 * (1 + 0.5*sin(phase_bottom)) * initial_frame_amplitude_scale;
reduced_shift = (0.5 * sin(phase_bottom) + 0.5) * initial_frame_shift_scale;
% 重新计算中心形状
distance_from_center = sqrt(x.^2 + y.^2);
pulse_influence = exp(-(distance_from_center/2).^2);
base = sin(sqrt(x.^2+y.^2))./sqrt(x.^2+y.^2+eps);
base_positive = abs(base);
% 重新计算底膜高度（降低突起）
z_bottom_initial = bottom_base_height + ...
    (squeeze(z_bottom_all(frame_idx,:,:)) - bottom_base_height - ...
    (base_positive * 2 * (1 + 0.5*sin(phase_bottom)) + (0.5 * sin(phase_bottom) + 0.5)) .* pulse_influence) + ...
    (base_positive * reduced_amplitude + reduced_shift) .* pulse_influence;
% 重新计算顶膜高度（对应降低凹陷）
z_top_initial = squeeze(z_top_all(frame_idx,:,:)) + ...
    1.0 * base_positive * (2 * (1 + 0.5*sin(phase_bottom)) - reduced_amplitude);
% 更新存储的高度数据
z_bottom_all(frame_idx,:,:) = z_bottom_initial;
z_top_all(frame_idx,:,:) = z_top_initial;

% 调整结束帧的中央突起高度
frame_idx = end_frame_idx;
phase_bottom = 2*pi * frame_idx/frames;
% 结束帧使用降低后的突起参数
reduced_amplitude = 2 * (1 + 0.5*sin(phase_bottom)) * final_frame_amplitude_scale;
reduced_shift = (0.5 * sin(phase_bottom) + 0.5) * final_frame_shift_scale;
% 重新计算底膜高度（降低突起）
z_bottom_final = bottom_base_height + ...
    (squeeze(z_bottom_all(frame_idx,:,:)) - bottom_base_height - ...
    (base_positive * 2 * (1 + 0.5*sin(phase_bottom)) + (0.5 * sin(phase_bottom) + 0.5)) .* pulse_influence) + ...
    (base_positive * reduced_amplitude + reduced_shift) .* pulse_influence;
% 重新计算顶膜高度（对应降低凹陷）
z_top_final = squeeze(z_top_all(frame_idx,:,:)) + ...
    1.0 * base_positive * (2 * (1 + 0.5*sin(phase_bottom)) - reduced_amplitude);
% 更新存储的高度数据
z_bottom_all(frame_idx,:,:) = z_bottom_final;
z_top_all(frame_idx,:,:) = z_top_final;

% ===== 增强版交互式调整部分 =====
fprintf('正在准备交互式调整视图...\n');
% 明确设置窗口大小
fig_width = 1000;
fig_height = 800;
% 获取第一帧数据用于预览
current_frame = start_frame_idx;
next_frame_idx = mod(start_frame_idx, frames) + 1;
dt = 1 / 15;  % 使用默认帧率计算

% 初始化图形句柄存储结构
handles = struct();

% 创建主交互窗口
fig = figure('Position', [100 100 fig_width fig_height], ...
             'Name', '膜系统交互调整', ...
             'MenuBar', 'none');
handles.fig = fig;

% 创建参数控制面板（左侧）
uipanel('Parent', fig, 'Position', [0 0 0.25 1], 'Title', '参数调整', 'BackgroundColor', [0.95 0.95 0.95]);

% 1. 透明度调整滑块
add_slider(fig, [0.05 0.9 0.18 0.03], [0.05 0.92 0.18 0.05], ...
           '底膜透明度', bottom_alpha, 0, 1, @(s) update_alpha(s, 'bottom'));
add_slider(fig, [0.05 0.85 0.18 0.03], [0.05 0.87 0.18 0.05], ...
           '顶膜透明度', top_alpha, 0, 1, @(s) update_alpha(s, 'top'));
add_slider(fig, [0.05 0.8 0.18 0.03], [0.05 0.82 0.18 0.05], ...
           '中间膜透明度', middle_alpha, 0, 1, @(s) update_alpha(s, 'middle'));

% 2. 箭头参数调整
add_slider(fig, [0.05 0.7 0.18 0.03], [0.05 0.72 0.18 0.05], ...
           '箭头密度', arrow_density, 1, 5, @(s) update_arrow_param(s, 'density'));
add_slider(fig, [0.05 0.65 0.18 0.03], [0.05 0.67 0.18 0.05], ...
           '箭头大小', arrow_scale, 0.1, 2, @(s) update_arrow_param(s, 'scale'));

% 3. 帧控制按钮
uicontrol('Parent', fig, 'Style', 'pushbutton', 'Position', [30 120 80 30], ...
          'String', '上一帧', 'Callback', @prev_frame);
uicontrol('Parent', fig, 'Style', 'pushbutton', 'Position', [120 120 80 30], ...
          'String', '下一帧', 'Callback', @next_frame);
uicontrol('Parent', fig, 'Style', 'text', 'Position', [70 155 80 20], ...
          'String', '帧控制', 'HorizontalAlignment', 'center');

% 4. 箭头显示控制复选框
uicontrol('Parent', fig, 'Style', 'checkbox', 'Position', [30 80 170 20], ...
          'String', '显示底膜箭头', 'Value', show_arrow_bottom, ...
          'Callback', @(c) update_arrow_visibility(c, 'bottom'));
uicontrol('Parent', fig, 'Style', 'checkbox', 'Position', [30 60 170 20], ...
          'String', '显示顶膜箭头', 'Value', show_arrow_top, ...
          'Callback', @(c) update_arrow_visibility(c, 'top'));
uicontrol('Parent', fig, 'Style', 'checkbox', 'Position', [30 40 170 20], ...
          'String', '显示中间膜箭头', 'Value', show_arrow_middle, ...
          'Callback', @(c) update_arrow_visibility(c, 'middle'));

% 5. 确认按钮
uicontrol('Parent', fig, 'Style', 'pushbutton', 'Position', [30 10 170 30], ...
          'String', '确认设置并生成视频', 'Callback', @confirm_settings, ...
          'BackgroundColor', [0.9 1 0.9]);

% 初始化绘图区域（右侧）
axes('Parent', fig, 'Position', [0.25 0 0.75 1]);
hold on;
title('请调整视图（旋转、缩放），完成后点击确认按钮');

% 绘制初始图形
update_plot(current_frame);

% 存储句柄到图形对象
setappdata(fig, 'handles', handles);
setappdata(fig, 'params', struct( ...
    'bottom_alpha', bottom_alpha, ...
    'top_alpha', top_alpha, ...
    'middle_alpha', middle_alpha, ...
    'arrow_density', arrow_density, ...
    'arrow_scale', arrow_scale, ...
    'show_arrow_bottom', show_arrow_bottom, ...
    'show_arrow_top', show_arrow_top, ...
    'show_arrow_middle', show_arrow_middle, ...
    'current_frame', current_frame ...
));

% 显示操作提示
msgbox('交互调整提示：\n1. 使用鼠标拖动旋转视图\n2. 滚轮缩放视图\n3. 调整左侧参数实时预览\n4. 完成后点击"确认设置并生成视频"', ...
       '操作指南', 'modal');

% 等待用户交互
waitfor(fig);


function update_alpha(slider, membrane_type)
    val = get(slider, 'Value');
    params = getappdata(gcf, 'params');
    handles = getappdata(gcf, 'handles');
    
    switch membrane_type
        case 'bottom'
            params.bottom_alpha = val;
            if isfield(handles, 'h_bottom')
                set(handles.h_bottom, 'FaceAlpha', val);
            end
        case 'top'
            params.top_alpha = val;
            if isfield(handles, 'h_top')
                set(handles.h_top, 'FaceAlpha', val);
            end
        case 'middle'
            params.middle_alpha = val;
            if isfield(handles, 'h_middle')
                set(handles.h_middle, 'FaceAlpha', val);
            end
    end
    setappdata(gcf, 'params', params);
end

function update_arrow_param(slider, param_type)
    val = get(slider, 'Value');
    if strcmp(param_type, 'density')
        val = round(val);  % 密度为整数
    end
    params = getappdata(gcf, 'params');
    
    switch param_type
        case 'density'
            params.arrow_density = val;
        case 'scale'
            params.arrow_scale = val;
    end
    setappdata(gcf, 'params', params);
    
    % 重新绘制箭头
    update_plot(params.current_frame);
end

function update_arrow_visibility(checkbox, membrane_type)
    val = get(checkbox, 'Value');
    params = getappdata(gcf, 'params');
    
    switch membrane_type
        case 'bottom'
            params.show_arrow_bottom = val;
        case 'top'
            params.show_arrow_top = val;
        case 'middle'
            params.show_arrow_middle = val;
    end
    setappdata(gcf, 'params', params);
    
    % 重新绘制箭头
    update_plot(params.current_frame);
end

function prev_frame(~, ~)
    params = getappdata(gcf, 'params');
    params.current_frame = mod(params.current_frame - 2, frames) + 1;
    setappdata(gcf, 'params', params);
    update_plot(params.current_frame);
end

function next_frame(~, ~)
    params = getappdata(gcf, 'params');
    params.current_frame = mod(params.current_frame, frames) + 1;
    setappdata(gcf, 'params', params);
    update_plot(params.current_frame);
end

function update_plot(frame_idx)
    fig = gcf;
    handles = getappdata(fig, 'handles');
    params = getappdata(fig, 'params');
    
    % 清除现有绘图
    if isfield(handles, 'h_bottom'), delete(handles.h_bottom); end
    if isfield(handles, 'h_top'), delete(handles.h_top); end
    if isfield(handles, 'h_middle'), delete(handles.h_middle); end
    if isfield(handles, 'arrows'), delete(handles.arrows); end
    
    % 获取当前帧数据
    z_bottom = squeeze(z_bottom_all(frame_idx,:,:));
    z_top = squeeze(z_top_all(frame_idx,:,:));
    z_middle = squeeze(z_middle_all(frame_idx,:,:));
    next_frame = mod(frame_idx, frames) + 1;
    
    % 计算速度场
    vz_bottom_raw = squeeze(z_bottom_all(next_frame,:,:) - z_bottom_all(frame_idx,:,:)) / dt;
    vz_top_raw = squeeze(z_top_all(next_frame,:,:) - z_top_all(frame_idx,:,:)) / dt;
    vz_middle_raw = squeeze(z_middle_all(next_frame,:,:) - z_middle_all(frame_idx,:,:)) / dt;
    vz_bottom = max(min(vz_bottom_raw, max_arrow_speed), -max_arrow_speed);
    vz_top = max(min(vz_top_raw, max_arrow_speed), -max_arrow_speed);
    vz_middle = max(min(vz_middle_raw, max_arrow_speed), -max_arrow_speed);
    
    % 计算法向量
    distance_from_center = sqrt(x.^2 + y.^2);
    pulse_influence = exp(-(distance_from_center/2).^2);
    [dx_bottom, dy_bottom] = gradient(z_bottom, 0.3, 0.3);
    normal_mag_bottom = sqrt(1 + dx_bottom.^2 + dy_bottom.^2);
    nx_bottom = -dx_bottom ./ normal_mag_bottom;
    ny_bottom = -dy_bottom ./ normal_mag_bottom;
    nz_bottom = 1 ./ normal_mag_bottom;
    
    [dx_top, dy_top] = gradient(z_top, 0.3, 0.3);
    normal_mag_top = sqrt(1 + dx_top.^2 + dy_top.^2);
    nx_top = -dx_top ./ normal_mag_top;
    ny_top = -dy_top ./ normal_mag_top;
    nz_top = 1 ./ normal_mag_top;
    
    [dx_middle, dy_middle] = gradient(z_middle, 0.3, 0.3);
    normal_mag_middle = sqrt(1 + dx_middle.^2 + dy_middle.^2);
    nx_middle = -dx_middle ./ normal_mag_middle;
    ny_middle = -dy_middle ./ normal_mag_middle;
    nz_middle = 1 ./ normal_mag_middle;
    
    % 绘制三层膜
    handles.h_middle = surf(x, y, z_middle, 'Parent', gca);
    set(handles.h_middle, 'FaceAlpha', params.middle_alpha, 'FaceColor', '#E0FFFF', 'EdgeAlpha', 0);
    
    handles.h_bottom = surf(x, y, z_bottom, 'Parent', gca);
    set(handles.h_bottom, 'FaceAlpha', params.bottom_alpha, 'FaceColor', '#C9A0DC', 'EdgeAlpha', 0);
    
    handles.h_top = surf(x, y, z_top, 'Parent', gca);
    set(handles.h_top, 'FaceAlpha', params.top_alpha, 'FaceColor', '#FF9BB3', 'EdgeAlpha', 0);
    
    % 绘制箭头
    sparse_idx = 1:params.arrow_density:size(x,1);
    x_sparse = x(sparse_idx, sparse_idx);
    y_sparse = y(sparse_idx, sparse_idx);
    z_bottom_sparse = z_bottom(sparse_idx, sparse_idx);
    z_top_sparse = z_top(sparse_idx, sparse_idx);
    z_middle_sparse = z_middle(sparse_idx, sparse_idx);
    
    % 下采样法向量和速度
    nx_bottom_sub = nx_bottom(sparse_idx, sparse_idx);
    ny_bottom_sub = ny_bottom(sparse_idx, sparse_idx);
    nz_bottom_sub = nz_bottom(sparse_idx, sparse_idx);
    vz_bottom_sub = vz_bottom(sparse_idx, sparse_idx);
    
    nx_top_sub = nx_top(sparse_idx, sparse_idx);
    ny_top_sub = ny_top(sparse_idx, sparse_idx);
    nz_top_sub = nz_top(sparse_idx, sparse_idx);
    vz_top_sub = vz_top(sparse_idx, sparse_idx);
    
    nx_middle_sub = nx_middle(sparse_idx, sparse_idx);
    ny_middle_sub = ny_middle(sparse_idx, sparse_idx);
    nz_middle_sub = nz_middle(sparse_idx, sparse_idx);
    vz_middle_sub = vz_middle(sparse_idx, sparse_idx);
    
    % 箭头掩码
    pulse_influence_sub = pulse_influence(sparse_idx, sparse_idx);
    center_mask = pulse_influence_sub > center_region_threshold;
    speed_mask_bottom = (abs(vz_bottom_sub) > speed_threshold) & (abs(vz_bottom_sub) <= max_arrow_speed);
    speed_mask_top = (abs(vz_top_sub) > speed_threshold) & (abs(vz_top_sub) <= max_arrow_speed);
    speed_mask_middle = (abs(vz_middle_sub) > speed_threshold) & (abs(vz_middle_sub) <= max_arrow_speed);
    
    % 绘制选中的箭头
    handles.arrows = [];
    if params.show_arrow_bottom
        mask = center_mask & speed_mask_bottom;
        if any(mask(:))
            h = quiver3(x_sparse(mask), y_sparse(mask), z_bottom_sparse(mask), ...
                nx_bottom_sub(mask).*vz_bottom_sub(mask), ...
                ny_bottom_sub(mask).*vz_bottom_sub(mask), ...
                nz_bottom_sub(mask).*vz_bottom_sub(mask), ...
                params.arrow_scale, 'Color', [0 0 1], 'LineWidth', arrow_line_width, ...
                'MaxHeadSize', arrow_head_size, 'AutoScale', 'off');
            handles.arrows = [handles.arrows, h];
        end
    end
    
    if params.show_arrow_top
        mask = center_mask & speed_mask_top;
        if any(mask(:))
            h = quiver3(x_sparse(mask), y_sparse(mask), z_top_sparse(mask), ...
                nx_top_sub(mask).*vz_top_sub(mask), ...
                ny_top_sub(mask).*vz_top_sub(mask), ...
                nz_top_sub(mask).*vz_top_sub(mask), ...
                params.arrow_scale, 'Color', [1 0 0], 'LineWidth', arrow_line_width, ...
                'MaxHeadSize', arrow_head_size, 'AutoScale', 'off');
            handles.arrows = [handles.arrows, h];
        end
    end
    
    if params.show_arrow_middle
        mask = center_mask & speed_mask_middle;
        if any(mask(:))
            h = quiver3(x_sparse(mask), y_sparse(mask), z_middle_sparse(mask), ...
                nx_middle_sub(mask).*vz_middle_sub(mask), ...
                ny_middle_sub(mask).*vz_middle_sub(mask), ...
                nz_middle_sub(mask).*vz_middle_sub(mask), ...
                params.arrow_scale, 'Color', [0 0.5 0], 'LineWidth', arrow_line_width, ...
                'MaxHeadSize', arrow_head_size, 'AutoScale', 'off');
            handles.arrows = [handles.arrows, h];
        end
    end
    
    % 设置视图属性
    view(30, 30);
    lighting gouraud;
    camlight('headlight');
    xlabel('X');
    ylabel('Y');
    zlabel('Z');
    axis equal;
    title(sprintf('帧 %d/%d', frame_idx, frames));
    hold off;
    
    % 更新句柄
    setappdata(fig, 'handles', handles);
end

function confirm_settings(~, ~)
    % 保存当前视图参数
    params = getappdata(gcf, 'params');
    [az, el] = view(gca);
    axis_limits = axis(gca);
    
    % 关闭交互窗口
    close(gcf);
    
    % ===== 生成视频部分 =====
    videoFile = '3d_membrane_vector_field_interactive.avi';
    writerObj = VideoWriter(videoFile, 'MPEG-4');
    writerObj.FrameRate = 15;
    open(writerObj);
    fprintf('正在生成视频...\n');
    
    for j = start_frame_idx:start_frame_idx+frames-1
        frame_idx = mod(j-1, frames) + 1;
        next_frame_idx = mod(j, frames) + 1;
        dt = 1 / writerObj.FrameRate;
        
        % 计算速度
        vz_bottom_raw = squeeze(z_bottom_all(next_frame_idx,:,:) - z_bottom_all(frame_idx,:,:)) / dt;
        vz_top_raw = squeeze(z_top_all(next_frame_idx,:,:) - z_top_all(frame_idx,:,:)) / dt;
        vz_middle_raw = squeeze(z_middle_all(next_frame_idx,:,:) - z_middle_all(frame_idx,:,:)) / dt;
        
        vz_bottom = max(min(vz_bottom_raw, max_arrow_speed), -max_arrow_speed);
        vz_top = max(min(vz_top_raw, max_arrow_speed), -max_arrow_speed);
        vz_middle = max(min(vz_middle_raw, max_arrow_speed), -max_arrow_speed);
        
        % 当前帧高度
        z_bottom = squeeze(z_bottom_all(frame_idx,:,:));
        z_top = squeeze(z_top_all(frame_idx,:,:));
        z_middle = squeeze(z_middle_all(frame_idx,:,:));
        
        % 计算法向量
        distance_from_center = sqrt(x.^2 + y.^2);
        pulse_influence = exp(-(distance_from_center/2).^2);
        [dx_bottom, dy_bottom] = gradient(z_bottom, 0.3, 0.3);
        normal_mag_bottom = sqrt(1 + dx_bottom.^2 + dy_bottom.^2);
        nx_bottom = -dx_bottom ./ normal_mag_bottom;
        ny_bottom = -dy_bottom ./ normal_mag_bottom;
        nz_bottom = 1 ./ normal_mag_bottom;
        
        [dx_top, dy_top] = gradient(z_top, 0.3, 0.3);
        normal_mag_top = sqrt(1 + dx_top.^2 + dy_top.^2);
        nx_top = -dx_top ./ normal_mag_top;
        ny_top = -dy_top ./ normal_mag_top;
        nz_top = 1 ./ normal_mag_top;
        
        [dx_middle, dy_middle] = gradient(z_middle, 0.3, 0.3);
        normal_mag_middle = sqrt(1 + dx_middle.^2 + dy_middle.^2);
        nx_middle = -dx_middle ./ normal_mag_middle;
        ny_middle = -dy_middle ./ normal_mag_middle;
        nz_middle = 1 ./ normal_mag_middle;
        
        % 绘图
        fig = figure('Visible', 'off', 'Position', [100 100 fig_width fig_height]);
        set(fig, 'Renderer', 'OpenGL');
        hold on;
        
        % 绘制三层膜（应用交互调整的透明度）
        h_middle = surf(x, y, z_middle);
        set(h_middle, 'FaceAlpha', params.middle_alpha, 'FaceColor', '#F5F5F5', 'EdgeAlpha', 0);
        
        h_bottom = surf(x, y, z_bottom);
        set(h_bottom, 'FaceAlpha', params.bottom_alpha, 'FaceColor', '#C9A0DC', 'EdgeAlpha', 0);
        
        h_top = surf(x, y, z_top);
        set(h_top, 'FaceAlpha', params.top_alpha, 'FaceColor', '#FF9BB3', 'EdgeAlpha', 0);
        
        % 绘制箭头（应用交互调整的参数）
        sparse_idx = 1:params.arrow_density:size(x,1);
        x_sparse = x(sparse_idx, sparse_idx);
        y_sparse = y(sparse_idx, sparse_idx);
        z_bottom_sparse = z_bottom(sparse_idx, sparse_idx);
        z_top_sparse = z_top(sparse_idx, sparse_idx);
        z_middle_sparse = z_middle(sparse_idx, sparse_idx);
        
        nx_bottom_sub = nx_bottom(sparse_idx, sparse_idx);
        ny_bottom_sub = ny_bottom(sparse_idx, sparse_idx);
        nz_bottom_sub = nz_bottom(sparse_idx, sparse_idx);
        vz_bottom_sub = vz_bottom(sparse_idx, sparse_idx);
        
        nx_top_sub = nx_top(sparse_idx, sparse_idx);
        ny_top_sub = ny_top(sparse_idx, sparse_idx);
        nz_top_sub = nz_top(sparse_idx, sparse_idx);
        vz_top_sub = vz_top(sparse_idx, sparse_idx);
        
        nx_middle_sub = nx_middle(sparse_idx, sparse_idx);
        ny_middle_sub = ny_middle(sparse_idx, sparse_idx);
        nz_middle_sub = nz_middle(sparse_idx, sparse_idx);
        vz_middle_sub = vz_middle(sparse_idx, sparse_idx);
        
        % 箭头掩码
        pulse_influence_sub = pulse_influence(sparse_idx, sparse_idx);
        center_mask = pulse_influence_sub > center_region_threshold;
        speed_mask_bottom = (abs(vz_bottom_sub) > speed_threshold) & (abs(vz_bottom_sub) <= max_arrow_speed);
        speed_mask_top = (abs(vz_top_sub) > speed_threshold) & (abs(vz_top_sub) <= max_arrow_speed);
        speed_mask_middle = (abs(vz_middle_sub) > speed_threshold) & (abs(vz_middle_sub) <= max_arrow_speed);
        
        % 绘制选中的箭头
        if params.show_arrow_bottom
            mask = center_mask & speed_mask_bottom;
            if any(mask(:))
                quiver3(x_sparse(mask), y_sparse(mask), z_bottom_sparse(mask), ...
                    nx_bottom_sub(mask).*vz_bottom_sub(mask), ...
                    ny_bottom_sub(mask).*vz_bottom_sub(mask), ...
                    nz_bottom_sub(mask).*vz_bottom_sub(mask), ...
                    params.arrow_scale, 'Color', [0 0 1], 'LineWidth', arrow_line_width, ...
                    'MaxHeadSize', arrow_head_size, 'AutoScale', 'off');
            end
        end
        
        if params.show_arrow_top
            mask = center_mask & speed_mask_top;
            if any(mask(:))
                quiver3(x_sparse(mask), y_sparse(mask), z_top_sparse(mask), ...
                    nx_top_sub(mask).*vz_top_sub(mask), ...
                    ny_top_sub(mask).*vz_top_sub(mask), ...
                    nz_top_sub(mask).*vz_top_sub(mask), ...
                    params.arrow_scale, 'Color', [1 0 0], 'LineWidth', arrow_line_width, ...
                    'MaxHeadSize', arrow_head_size, 'AutoScale', 'off');
            end
        end
        
        if params.show_arrow_middle
            mask = center_mask & speed_mask_middle;
            if any(mask(:))
                quiver3(x_sparse(mask), y_sparse(mask), z_middle_sparse(mask), ...
                    nx_middle_sub(mask).*vz_middle_sub(mask), ...
                    ny_middle_sub(mask).*vz_middle_sub(mask), ...
                    nz_middle_sub(mask).*vz_middle_sub(mask), ...
                    params.arrow_scale, 'Color', [0 0.5 0], 'LineWidth', arrow_line_width, ...
                    'MaxHeadSize', arrow_head_size, 'AutoScale', 'off');
            end
        end
        
        % 应用交互调整的视图参数
        axis(axis_limits);
        axis equal;
        view(az, el);
        lighting gouraud;
        camlight('headlight');
        xlabel('X');
        ylabel('Y');
        zlabel('Z');
        title(sprintf('三层膜系统的速度场 (帧 %d/%d)', frame_idx, frames));
        drawnow;
        
        % 捕获帧并写入视频
        frame = getframe(fig);
        writeVideo(writerObj, frame);
        close(fig);
        
        fprintf('处理帧 %d/%d\r', frame_idx, frames);
    end
    
    close(writerObj);
    fprintf('\n视频已导出至: %s\n', fullfile(pwd, videoFile));
end


function add_slider(fig, pos_slider, pos_text, label, val, minval, maxval, callback)
    uicontrol('Parent', fig, 'Style', 'text', 'Position', pos_text, ...
              'String', label, 'HorizontalAlignment', 'left');
    slider = uicontrol('Parent', fig, 'Style', 'slider', 'Position', pos_slider, ...
                       'Min', minval, 'Max', maxval, 'Value', val, ...
                       'Callback', callback);
    set(slider, 'UserData', label);
end